"""Checks a volume of Pi Roam that was restored from a backup, and prints only counts and ids. It fails unless every
database is whole, each conversation agrees with its transcript, and the data is from the last day.

usage: check.py HOME SCRATCH
"""

import json
import shutil
import sqlite3
import sys
import time
from pathlib import Path

home, scratch = map(Path, sys.argv[1:])
data = home / ".local/share/pi/pis/default"
MAIN = 1
# The backup can catch Roam between writing an entry and its transcript.
BEHIND = 20
problems = []
counts = dict.fromkeys(["databases", "sessions", "conversations", "entries"], 0)


def opened(store):
    """A copy, because SQLite writes beside a database that was in use."""
    shutil.rmtree(scratch / "store", ignore_errors=True)
    (scratch / "store").mkdir()
    for name in ("store.sqlite", "store.sqlite-wal"):
        if (store / name).exists():
            shutil.copy(store / name, scratch / "store" / name)
    return sqlite3.connect(scratch / "store/store.sqlite")


def written(session, conversation):
    """The ids in the transcript. Of several files, the last one goes on."""
    name = session
    if conversation["id"] != MAIN:
        name += ("/subagents/" if conversation.get("owner") is not None else "/") + str(conversation["id"])
    files = [home / f"transcripts/{name}{copy}.jsonl" for copy in ["", *(f".{n}" for n in range(2, 100))]]
    last = [file for file in files if file.exists()][-1:]
    ids = []
    for line in last and last[0].read_bytes().split(b"\n")[1:]:
        try:
            ids.append(str(json.loads(line)["id"]))
        except (ValueError, KeyError):
            # Only the last line can be cut off.
            break
    return ids


for store in [data / "server", *sorted((data / "workers").iterdir())]:
    if not (store / "store.sqlite").exists():
        continue
    try:
        with opened(store) as database:
            counts["databases"] += 1
            if database.execute("PRAGMA integrity_check").fetchall() != [("ok",)]:
                problems.append(f"the database of {store.name} is damaged")
                continue
            if store.name == "server":
                continue
            rows = {
                table: [json.loads(record) for (record,) in database.execute(f'SELECT record FROM "pi.harness.durable:{table}" ORDER BY id')]
                for table in ("conversations", "entries")
            }
    except sqlite3.Error as e:
        problems.append(f"the database of {store.name} can't be read: {e}")
        continue
    counts["sessions"] += 1
    for conversation in rows["conversations"]:
        ids = [str(entry["id"]) for entry in rows["entries"] if entry["conversationId"] == conversation["id"]]
        counts["conversations"] += 1
        counts["entries"] += len(ids)
        there = written(store.name, conversation)
        # Either of the two can be a little ahead.
        both = min(len(ids), len(there))
        if ids[:both] != there[:both] or abs(len(ids) - len(there)) > BEHIND:
            problems.append(f"{store.name}/{conversation['id']} has {len(ids)} entries, and its transcript has others or {len(there)}")

if not counts["entries"]:
    problems.append("there is no entry at all")
newest = max((file.stat().st_mtime for file in data.glob("*/**/store.sqlite*")), default=0)
hours = (time.time() - newest) / 3600
if hours > 26:
    problems.append(f"the newest data is {hours:.0f} hours old")

print(", ".join(f"{count} {name}" for name, count in counts.items()) + f", the newest from {hours:.1f} hours ago")
print("\n".join(problems[:50]) or "OK: the restored backup of Roam is whole")
sys.exit(bool(problems))
