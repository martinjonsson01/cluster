#!/usr/bin/env python3
"""Find values of HelmReleases that their chart doesn't know.

Helm ignores such a value silently, so a renamed setting just stops working.
A value counts as known if the chart's values.schema.json or values.yaml has
it, or if a template reads it. Below a map that the chart leaves open, such as
annotations or resources, every key is fine.

Run it from the root of the repository: nix run .#check-helm-values
"""

import concurrent.futures
import json
import os
import pathlib
import re
import subprocess
import sys
import tarfile
import tempfile

import yaml

CACHE = pathlib.Path(os.environ.get("XDG_CACHE_HOME") or pathlib.Path.home() / ".cache") / "check-helm-values"
LOADER = getattr(yaml, "CSafeLoader", yaml.SafeLoader)


def read_paths(template):
    return {tuple(path.strip(".").split(".")) for path in re.findall(r"\.Values((?:\.[\w-]+)+)", template)}


class Schema:
    """The parts of a JSON schema that apply to one value."""

    def __init__(self, root, nodes):
        self.root = root
        self.nodes = []
        pending = list(nodes)
        seen = set()
        while pending:
            node = pending.pop()
            if not isinstance(node, dict) or id(node) in seen:
                continue
            seen.add(id(node))
            self.nodes.append(node)
            if node.get("$ref", "").startswith("#"):
                pending.append(self.resolve(node["$ref"]))
            for keyword in ("allOf", "anyOf", "oneOf"):
                pending.extend(node.get(keyword, []))
            pending.extend(node.get(keyword) for keyword in ("if", "then", "else"))

    def resolve(self, reference):
        node = self.root
        for part in reference.lstrip("#").strip("/").split("/"):
            node = node.get(part.replace("~1", "/").replace("~0", "~"), {}) if part else node
        return node

    def child(self, key):
        """The schema of a key, or None if this schema has none for it."""
        found = []
        for node in self.nodes:
            named = [node["properties"][key]] if key in node.get("properties", {}) else []
            named += [s for pattern, s in node.get("patternProperties", {}).items() if re.search(pattern, key)]
            other = node.get("additionalProperties")
            found += named or ([other] if isinstance(other, dict) and other else [])
        return Schema(self.root, found) if found else None

    def lists_keys(self):
        """Whether a key that child() doesn't find is wrong, not just undescribed."""
        remote = any(not node.get("$ref", "#").startswith("#") for node in self.nodes)
        return not remote and any(
            node.get("properties") or node.get("additionalProperties") is False for node in self.nodes
        )

    def item(self):
        return Schema(self.root, [node.get("items") for node in self.nodes])


class Chart:
    def __init__(self, files, prefix=""):
        def read(name):
            return files.get(prefix + name, b"").decode(errors="replace")

        metadata = yaml.load(read("Chart.yaml"), LOADER)
        requirements = yaml.load(read("requirements.yaml"), LOADER) or {}
        declared = (metadata.get("dependencies") or []) + (requirements.get("dependencies") or [])
        self.name = metadata["name"]
        self.is_library = metadata.get("type") == "library"
        self.defaults = yaml.load(read("values.yaml"), LOADER) or {}
        schema = json.loads(read("values.schema.json") or "null")
        self.schema = schema and Schema(schema, [schema])
        text = "\n".join(
            content.decode(errors="replace")
            for name, content in files.items()
            if name.startswith(prefix + "templates/")
        )
        # A default can be a template too. Comments can mention settings that are gone.
        text += "\n" + re.sub(r"^\s*#.*$", "", read("values.yaml"), flags=re.M)
        self.actions = re.findall(r"\{\{(.*?)\}\}", re.sub(r"\{\{-?\s*/\*.*?\*/\s*-?\}\}", "", text, flags=re.S), re.S)

        self.subcharts = {}
        for name in files:
            match = re.fullmatch(re.escape(prefix) + r"charts/([^/]+)/Chart\.yaml", name)
            if not match:
                continue
            chart = Chart(files, f"{prefix}charts/{match[1]}/")
            if chart.is_library:
                # The templates of a library read the values of the chart that uses it.
                self.actions += chart.actions
                continue
            aliases = [d.get("alias") or d["name"] for d in declared if d["name"] == chart.name]
            self.subcharts.update(dict.fromkeys(aliases or [chart.name], chart))

        self.find_reads()
        for dependency in declared:
            for path in (dependency.get("condition") or "").split(","):
                self.reads.add(tuple(path.strip().split(".")))

    def find_reads(self):
        self.reads = set()  # paths that a template names
        self.dumps = set()  # paths whose whole content a template takes
        self.names = set()  # every key that a template names, below any path
        variables = {}
        dots = [set()]  # the paths that the dot stands for, per open block
        for action in self.actions:
            paths = read_paths(action)
            # index .Values.a "b" "c" reads the path a.b.c
            for path, keys in re.findall(r'\b(?:index|get)\s+\$?\.Values((?:\.[\w-]+)*)((?:\s+"[^"]+")+)', action):
                paths.add((*path.split(".")[1:], *re.findall(r'"([^"]+)"', keys)))
            if re.search(r"\.Values\b(?!\.\w)", action):
                paths.add(())
            self.reads |= paths
            self.names.update(re.findall(r"\.([\w-]+)", action), re.findall(r'"([\w-]+)"', action))

            whole = paths - {()}
            for variable in re.findall(r"\$\w+", action):
                whole |= variables.get(variable, set())
            if re.search(r"(?<![\w.$)])\.(?![\w.])", action):
                whole |= dots[-1]
            if re.search(r"\b(toYaml|toJson|toPrettyJson|toToml|range|tpl)\b", action):
                self.dumps |= whole
            if assigned := re.match(r"-?\s*(\$\w+)\s*:?=", action):
                variables.setdefault(assigned[1], set()).update(whole)
            keyword = re.match(r"-?\s*(\w*)", action)[1]
            if keyword in ("with", "range", "if", "define", "block"):
                dots.append({"with": whole, "if": dots[-1]}.get(keyword, set()))
            elif keyword == "end" and len(dots) > 1:
                dots.pop()

    def template_reads(self, path):
        return any(read[: len(path)] == path for read in self.reads)

    def template_may_read(self, path):
        ancestors = [path[:length] for length in range(len(path))]
        return (
            any(ancestor in self.dumps for ancestor in ancestors)
            # The value went into a variable, a "with" or a helper, so only the name can be compared.
            or (path[-1] in self.names and any(ancestor in self.reads for ancestor in ancestors))
        )

    def knows_global(self, path):
        return not self.unknown({"global": nest(path)}, own=True) or any(
            chart.knows_global(path) for chart in self.subcharts.values()
        )

    def unknown(self, values, own=False):
        """The paths in values that neither this chart nor a chart in it knows."""
        return list(self.walk(values, (), self.schema, self.defaults, own))

    def walk(self, values, path, schema, defaults, own):
        if isinstance(values, list):
            for index, value in enumerate(values):
                if schema:
                    yield from self.walk(value, path + (str(index),), schema.item(), None, own)
            return
        if not isinstance(values, dict):
            return
        for key, value in values.items():
            key = str(key)
            here = path + (key,)
            if not path and key in self.subcharts:
                for rest in self.subcharts[key].unknown(value):
                    if not self.template_reads(here + rest):
                        yield here + rest
                continue
            if not own and path == ("global",) and any(c.knows_global((key,)) for c in self.subcharts.values()):
                continue
            below_schema = schema.child(key) if schema else None
            below_defaults = defaults.get(key) if isinstance(defaults, dict) else None
            if below_schema or (isinstance(defaults, dict) and key in defaults):
                yield from self.walk(value, here, below_schema, below_defaults, own)
            elif self.template_reads(here):
                continue
            elif schema and schema.lists_keys():
                yield here
            # An empty default is a map that the chart leaves open.
            elif (defaults or not path) and not self.template_may_read(here):
                yield here


def nest(path):
    return {path[0]: nest(path[1:])} if path else None


def load_documents(root):
    kinds = ("HelmRelease", "HelmRepository", "OCIRepository")
    for file in sorted(root.rglob("*.yaml")):
        text = file.read_text()
        if re.search(rf"^kind: ({'|'.join(kinds)})\b", text, re.M):
            for document in yaml.load_all(text, LOADER):
                if document and document["kind"] in kinds:
                    yield file, document


def find_source(release, sources):
    """The address and the version of the chart of a HelmRelease."""
    spec = release["spec"]
    if "chartRef" in spec:
        source = sources[spec["chartRef"]["kind"], spec["chartRef"]["name"]]
        return source["url"], source["ref"]["tag"]
    chart = spec["chart"]["spec"]
    url = sources[chart["sourceRef"]["kind"], chart["sourceRef"]["name"]]["url"]
    return f"{url.rstrip('/')}/{chart['chart']}", chart["version"]


def load_chart(source):
    address, version = source
    archive = CACHE / (re.sub(r"[^\w.-]+", "_", f"{address}-{version}") + ".tgz")
    if not archive.exists():
        CACHE.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=CACHE) as folder:
            repository, name = address.rsplit("/", 1)
            chart = [address] if address.startswith("oci://") else [name, "--repo", repository]
            command = ["helm", "pull", *chart, "--version", version, "--destination", folder]
            result = subprocess.run(command, capture_output=True, text=True)
            if result.returncode:
                raise RuntimeError(result.stderr.strip())
            next(pathlib.Path(folder).glob("*.tgz")).rename(archive)
    with tarfile.open(archive) as tar:
        return Chart({m.name.split("/", 1)[1]: tar.extractfile(m).read() for m in tar if m.isfile()})


def files_with_values(file, release):
    """The values in the HelmRelease, and those that its kustomization.yaml makes a ConfigMap of."""
    yield file, release["spec"].get("values") or {}
    names = set()
    for source in release["spec"].get("valuesFrom") or []:
        if "targetPath" in source:
            yield file, nest(source["targetPath"].split("."))
        else:
            names.add(source["name"])
    kustomization = file.parent / "kustomization.yaml"
    if names and kustomization.exists():
        for generator in yaml.load(kustomization.read_text(), LOADER).get("configMapGenerator") or []:
            if generator["name"] in names:
                for entry in generator.get("files") or []:
                    values = file.parent / entry.split("=", 1)[-1]
                    yield values, yaml.load(values.read_text(), LOADER) or {}


def main():
    root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "kubernetes")
    documents = list(load_documents(root))
    sources = {
        (document["kind"], document["metadata"]["name"]): document["spec"]
        for _, document in documents
        if document["kind"] != "HelmRelease"
    }
    releases = [(file, document) for file, document in documents if document["kind"] == "HelmRelease"]
    if not releases:
        sys.exit(f"No HelmRelease in {root}")

    wanted = {find_source(release, sources) for _, release in releases}
    charts, failed = {}, {}
    with concurrent.futures.ThreadPoolExecutor(16) as pool:
        for source, future in [(source, pool.submit(load_chart, source)) for source in sorted(wanted)]:
            try:
                charts[source] = future.result()
            except Exception as error:
                failed[source] = error

    dead = 0
    for file, release in releases:
        source = find_source(release, sources)
        if source not in charts:
            continue
        # Values can be templates that read other values.
        read_by_values = read_paths(json.dumps(release["spec"].get("values"), default=str))
        for origin, values in files_with_values(file, release):
            for path in charts[source].unknown(values):
                if path in read_by_values:
                    continue
                dead += 1
                print(f"{origin}: {charts[source].name} {source[1]} doesn't know {'.'.join(path)}")
    for (address, version), error in failed.items():
        print(f"Not checked: {address} {version}: {error}")
    print(f"{len(releases)} HelmReleases, {len(charts)} charts, {dead} unknown values, {len(failed)} charts not checked")
    sys.exit(bool(dead or failed))


if __name__ == "__main__":
    main()
