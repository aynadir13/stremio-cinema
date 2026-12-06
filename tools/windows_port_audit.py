#!/usr/bin/env python3
"""Inventory Stremio Origin's Windows port blockers. No app is faked or built here."""
import argparse
import json
import re
from pathlib import Path

RULES = {
    "webos": r"(?i)\b(?:webos|luna|lunaservice|LSCall|LSRegister|com\.webos)\b",
    "posix": r"\b(?:fork|execve|epoll_create|inotify_init|dlopen|dlsym|pthread_create)\s*\(",
    "posix_headers": r"#\s*include\s*[<\"](?:unistd|dlfcn|sys/epoll|sys/inotify|linux/)",
    "sdl": r"\bSDL_(?:Init|CreateWindow|GL_CreateContext|RenderPresent)\s*\(",
    "gl": r"\b(?:glClear|glDrawArrays|glDrawElements|eglCreateContext)\s*\(",
    "entrypoint": r"\b(?:main|SDL_main|WinMain|wWinMain)\s*\(",
}
SKIP = {".git", "build", "dist", "node_modules"}
EXT = {".c", ".h", ".cc", ".cpp", ".hpp"}
def audit(root):
    data = {"source_files": 0, "build_files": [], "matches": {k: [] for k in RULES}}
    for path in root.rglob("*"):
        if not path.is_file() or any(part in SKIP for part in path.relative_to(root).parts):
            continue
        rel = path.relative_to(root).as_posix()
        if path.name in ("Makefile", "CMakeLists.txt", "meson.build") or path.suffix in (".mk", ".sln", ".vcxproj"):
            data["build_files"].append(rel)
        if path.suffix not in EXT:
            continue
        data["source_files"] += 1
        for line_num, line in enumerate(path.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
            for name, regex in RULES.items():
                if re.search(regex, line):
                    data["matches"][name].append({"path": rel, "line": line_num, "text": line.strip()[:160]})
    return data

if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--root", type=Path, default=Path("."))
    p.add_argument("--out", type=Path, default=Path("windows-port-audit.json"))
    a = p.parse_args()
    result = audit(a.root.resolve())
    a.out.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Sources: {result['source_files']}, build files: {len(result['build_files'])}")
    for key, hits in result["matches"].items():
        print(f"{key}: {len(hits)} matches, {len({x['path'] for x in hits})} files")
    print(f"Audit report: {a.out}")
