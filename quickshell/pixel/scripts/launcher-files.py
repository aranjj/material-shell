"""Bounded local name search. No content, history, or hidden folders indexed."""
import json
import os
import subprocess
import sys
from pathlib import Path

def search(query):
    home = Path.home()
    direct = query.startswith(("/", "~"))
    if direct:
        expanded = str(home) + query[1:] if query.startswith("~") else query
        if query == "~":
            expanded += "/"
        folder, needle = os.path.split(expanded)
        with os.scandir(folder) as it:
            paths = [Path(e.path) for e in it if (not e.name.startswith(".") or needle.startswith("."))
                     and needle.casefold() in e.name.casefold()]
    else:
        needle = query
        words = needle.split()
        if not words:
            return []
        cmd = ["fd", "-0", "-i", "-F", "--max-results", "400", "--threads", "2",
               "-E", "node_modules", "-E", "venv", "-E", "__pycache__", "-E", "target",
               "-E", "anaconda3", "-E", "dist", "-E", "build", "--max-depth", "8",
               "--", max(words, key=len), str(home)]
        try:
            raw = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=1.5).stdout
        except subprocess.TimeoutExpired as err:
            raw = err.stdout or b""
        paths = [Path(os.fsdecode(s)) for s in raw.split(b"\0")[:-1] if s]
        paths = [p for p in paths if all(w.casefold() in p.name.casefold() for w in words)]
    def rank(p):
        n = p.name.casefold()
        q = needle.casefold()
        return (n != q, p.stem.casefold() != q, not n.startswith(q), len(p.parts), len(n), n, str(p))
    return [dict(path=str(p), name=p.name, isDir=p.is_dir()) for p in sorted(paths, key=rank)[:32]]

if __name__ == "__main__":
    try:
        print(json.dumps(search(sys.argv[1])))
    except OSError:
        print("[]")
