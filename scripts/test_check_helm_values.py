import importlib.util
import json
import pathlib
import sys
import unittest

sys.dont_write_bytecode = True

spec = importlib.util.spec_from_file_location("check", pathlib.Path(__file__).with_name("check-helm-values.py"))
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)


def unknown(values, defaults="", templates="", schema=None, **files):
    chart = {
        "Chart.yaml": "name: test",
        "values.yaml": defaults,
        "templates/all.yaml": templates,
        "values.schema.json": json.dumps(schema),
        **files,
    }
    found = check.Chart({name: text.encode() for name, text in chart.items()}).unknown(values)
    return [".".join(path) for path in found]


class UnknownValues(unittest.TestCase):
    def test_renamed_setting(self):
        defaults = "settings: {autoDelete: ~}"
        templates = "{{ .Values.settings.autoDelete }}{{/* .Values.settings.oldName */}}"
        values = {"settings": {"oldName": True, "autoDelete": True}}
        self.assertEqual(unknown(values, defaults, templates), ["settings.oldName"])

    def test_value_that_only_a_template_reads(self):
        self.assertEqual(unknown({"a": {"b": 1, "c": 1}}, "a: {x: 1}", "{{ .Values.a.b }}"), ["a.c"])
        self.assertEqual(unknown({"a.b": {"c": 1}}, "", '{{ index .Values "a.b" "c" }}'), [])

    def test_open_maps(self):
        values = {"labels": {"any": 1}}
        defaults = "labels: {default: 1}"
        self.assertEqual(unknown(values, "labels: {}"), [])
        self.assertEqual(unknown(values, defaults), ["labels.any"])
        for template in (
            "{{ toYaml .Values.labels }}",
            "{{ with .Values.labels }}{{ if true }}{{ toYaml . | nindent 2 }}{{ end }}{{ end }}",
            "{{ $labels := .Values.labels }}{{ range $key, $value := $labels }}{{ end }}",
        ):
            self.assertEqual(unknown(values, defaults, template), [], template)

    def test_schema_wins_over_a_template_that_takes_everything(self):
        schema = {
            "properties": {
                "controllers": {"additionalProperties": {"$ref": "#/$defs/controller"}},
                "env": {"type": "object"},
            },
            "$defs": {"controller": {"properties": {"type": {}}}},
        }
        values = {"controllers": {"main": {"type": 1, "kind": 1}}, "env": {"ANY": 1}, "podLabels": {}}
        template = "{{ range .Values.controllers }}{{ end }}"
        self.assertEqual(unknown(values, "", template, schema), ["controllers.main.kind", "podLabels"])

    def test_subchart(self):
        files = {"charts/db/Chart.yaml": "name: db", "charts/db/values.yaml": "size: 1"}
        self.assertEqual(unknown({"db": {"size": 2, "sise": 2}}, **files), ["db.sise"])


if __name__ == "__main__":
    unittest.main()
