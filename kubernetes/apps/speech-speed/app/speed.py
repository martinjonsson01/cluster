"""Measures how fast three speech recognition models run on the CPU of this machine.

It uses public recordings only. One model at a time is on the disk.
"""
import hashlib, json, os, pathlib, shutil, signal, statistics, subprocess, time, urllib.request

WORK = pathlib.Path("/tmp/speech")
ROUNDS = 3
THREADS = [4, 8, os.cpu_count()]
URL = "http://127.0.0.1:8931"
# As many terms and tokens as a real list of hints: 165 Whisper tokens with "Glossary:".
HINTS = "Kubernetes, kubectl, Helm, Flux, Talos, Cilium, containerd, Longhorn, Prometheus, Grafana, Loki, Renovate, kustomize, etcd, Envoy, cloudflared, external-dns, cert-manager, GitHub, GitLab, Linux, NixOS, nixpkgs, systemd, cgroup, sudo, podman, docker-compose, PostgreSQL, RabbitMQ, SQLite, PyTorch, rustfmt, TypeScript, Haskell, JSON, YAML, https, API, CPU, GPU, SHA, PID, llama.cpp, Whisper, home-assistant, webhook"
GLOSSARY = f"Glossary: {HINTS}."

HF = "https://huggingface.co"
WHISPER = f"{HF}/ggerganov/whisper.cpp/resolve/5359861c739e955e79d9a303bcbc70fb988958b1"
QWEN = f"{HF}/ggml-org/Qwen3-ASR-1.7B-GGUF/resolve/3b2c29585c2180452ccb14d3b6b58127f352400d"
VAD = f"{HF}/ggml-org/whisper-vad/resolve/9ffd54a1e1ee413ddf265af9913beaf518d1639b"
# Release b5454 is the same commit as version 1.9.5.
PROGRAM = ("whisper.tar.gz", "https://github.com/ggml-org/whisper.cpp/releases/download/b5454/whisper-bin-ubuntu-x64.tar.gz",
           "a72becf15d7917f990f6313867a52638b82b7f9ef237fb0c980dac56a135781c")
# LibriVox recordings in the public domain, and the passages to cut: name, start, length in seconds.
RECORDINGS = [
    ("en.mp3", "https://archive.org/download/nonfiction045_1608_librivox/snf045_sunspots_maunder_ava_64kb.mp3",
     "7e69f487b707b4fc435c8649118ae9a555d9c2ba706f527bef1edad1153385f0",
     [("en-05", 59.3, 5.1), ("en-15", 99.0, 15.5), ("en-45", 122.1, 44.5)]),
    ("sv.mp3", "https://archive.org/download/jordens_inre_p_librivox/jordensinre_06_witt_64kb.mp3",
     "6340d60bc660bdf6110b9015b6ee6abb0d39d66edd6189342794f86b92865749",
     [("sv-05", 24.8, 5.5), ("sv-15", 42.4, 14.9), ("sv-45", 128.0, 45.0)]),
]
SERVER = ["--host", "127.0.0.1", "--port", "8931"]
WHISPER_SERVER = [WORK / "whisper/whisper-server", *SERVER, "-l", "auto", "-bs", "5", "-bo", "5", "--prompt", GLOSSARY]
MODELS = {
    "qwen3-asr-1.7b": (
        [("model.gguf", f"{QWEN}/Qwen3-ASR-1.7B-Q8_0.gguf", "cd5f5ce9d7c9c03ff47d54d7f2726e63a39e61e3001640c5d08b6e4d3aed1e6d"),
         ("mmproj.gguf", f"{QWEN}/mmproj-Qwen3-ASR-1.7B-Q8_0.gguf", "24eaf9a96fa94fe36ed0c1de68d44cccdb3f2229ee614e5b1b5bab951bc37883")],
        ["/app/llama-server", *SERVER, "-m", WORK / "model.gguf", "--mmproj", WORK / "mmproj.gguf",
         "-np", "1", "-c", "16384", "--no-webui", "--temp", "0", "--cache-ram", "0"]),
    "whisper-large-v3": (
        [("model.bin", f"{WHISPER}/ggml-large-v3-q5_0.bin", "d75795ecff3f83b5faa89d1900604ad8c780abd5739fae406de19f23ecd98ad1"),
         ("vad.bin", f"{VAD}/ggml-silero-v6.2.0.bin", "2aa269b785eeb53a82983a20501ddf7c1d9c48e33ab63a41391ac6c9f7fb6987")],
        [*WHISPER_SERVER, "-m", WORK / "model.bin", "--vad", "-vm", WORK / "vad.bin", "-sns",
         "--carry-initial-prompt", "-mc", "166"]),
    "whisper-large-v3-turbo": (
        [("model.bin", f"{WHISPER}/ggml-large-v3-turbo.bin", "1fc70f774d38eb169993ac391eea357ef47c88757ef72ee5943879b7e8e2bc69")],
        [*WHISPER_SERVER, "-m", WORK / "model.bin"]),
}


def fetch(name, url, sha256):
    path = WORK / name
    subprocess.run(["curl", "-fsSL", "--retry", "5", "--retry-all-errors", "-o", path, url], check=True)
    with open(path, "rb") as f:
        if hashlib.file_digest(f, "sha256").hexdigest() != sha256:
            raise SystemExit(f"{name}: wrong checksum")
    return path


def forget(path):
    "Drops a file from the page cache, so that the next start reads it from the disk."
    with open(path, "rb") as f:
        os.fsync(f.fileno())
        os.posix_fadvise(f.fileno(), 0, 0, os.POSIX_FADV_DONTNEED)


def start(command, threads):
    "Starts a server and returns it with the seconds until it answers."
    extra = ["-t", threads] + (["-tb", threads] if "llama" in str(command[0]) else [])
    with open(WORK / "server.log", "w") as log:
        begin = time.monotonic()
        # ggml also loads its libraries from the current directory, and the two programs have different versions.
        server = subprocess.Popen([str(a) for a in command + extra], stdout=log, stderr=log, cwd=pathlib.Path(command[0]).parent)
    while True:
        if server.poll() is not None:
            raise SystemExit("the server ended:\n" + (WORK / "server.log").read_text()[-3000:])
        try:
            urllib.request.urlopen(f"{URL}/health", timeout=2).read()
            return server, time.monotonic() - begin
        except OSError:
            time.sleep(0.05)


def stop(server):
    server.send_signal(signal.SIGTERM)
    server.wait(60)


def transcribe(model, clip):
    if model.startswith("qwen"):
        form = ["-F", "temperature=0", "-F", "max_tokens=4096", "-F", f"prompt=Vocabulary: {HINTS}.", f"{URL}/v1/audio/transcriptions"]
    else:
        form = ["-F", "response_format=json", f"{URL}/inference"]
    begin = time.monotonic()
    out = subprocess.run(["curl", "-fsS", "-F", f"file=@{WORK / clip}.wav", *form], check=True, capture_output=True, text=True).stdout
    return time.monotonic() - begin, " ".join(json.loads(out)["text"].split())


def measure(model, command, files, threads, show_text):
    for path in files:
        forget(path)
    server, cold = start(command, threads)
    stop(server)
    server, warm = start(command, threads)
    try:
        transcribe(model, next(iter(clips)))
        seconds = {clip: [] for clip in clips}
        for _ in range(ROUNDS):
            for clip in clips:
                taken, text = transcribe(model, clip)
                if show_text and not seconds[clip]:
                    print(f"text {model} {clip}: {text}")
                seconds[clip].append(taken)
        status = pathlib.Path(f"/proc/{server.pid}/status").read_text()
        maps = pathlib.Path(f"/proc/{server.pid}/maps").read_text()
        kernels = maps.split("libggml-cpu-")[1].split(".so")[0]
        peak = int(status.split("VmHWM:")[1].split()[0]) / 1e6
    finally:
        stop(server)
    print(f"done {model} {threads} threads, {kernels} kernels, load average {os.getloadavg()[0]:.1f}")
    head = f"{model:23} {threads:7}"
    rows = [f"{head}  load     from disk {cold:6.2f} s, from memory {warm:6.2f} s, peak memory {peak:.2f} GB"]
    for clip, s in seconds.items():
        rows.append(f"{head}  {clip} {clips[clip]:5.1f} s  median {statistics.median(s):6.2f} s  all " + " ".join(f"{x:.2f}" for x in s))
    print("\n".join(rows))
    return rows


shutil.rmtree(WORK, ignore_errors=True)
WORK.mkdir()
cpu = next(line.split(":")[1].strip() for line in open("/proc/cpuinfo") if line.startswith("model name"))
print(f"{cpu}, {os.cpu_count()} threads, load average {os.getloadavg()[0]:.1f}")
(WORK / "whisper").mkdir()
subprocess.run(["tar", "xzf", fetch(*PROGRAM), "-C", WORK / "whisper", "--strip-components=1", "--no-same-owner"], check=True)
clips = {}
for name, url, sha256, cuts in RECORDINGS:
    recording = fetch(name, url, sha256)
    for clip, begin, length in cuts:
        subprocess.run(["ffmpeg", "-v", "fatal", "-ss", str(begin), "-t", str(length), "-i", recording,
                        "-ar", "16000", "-ac", "1", WORK / f"{clip}.wav"], check=True)
        clips[clip] = length
table = []
for model, (files, command) in MODELS.items():
    paths = [fetch(*f) for f in files]
    print(f"fetched {model}, {sum(p.stat().st_size for p in paths) / 1e9:.2f} GB")
    for threads in THREADS:
        table += measure(model, command, paths, threads, threads == THREADS[0])
    for path in paths:
        path.unlink()
print("RESULT\n" + "\n".join(table) + "\nEND")
