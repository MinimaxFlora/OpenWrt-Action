#!/usr/bin/env python3
"""Reset source mtimes to each repository's HEAD commit time.

OpenWrt stamp names hash `find <dir> -type f -printf "%p%T@"`, so fresh
clone checkout times rename every prepared stamp and a restored GHCR
cache rebuilds tools/toolchain anyway. Per-file commit times (the
git-restore-mtime approach) need full history, but every clone here is
--depth 1; one HEAD time per repository is identical for the same SHA
and still moves when the source advances, which is the semantics the
stamp hash needs. See docs/pitfalls.md.

Runs after clone-extra-packages.sh, so its sed/curl edits are covered,
and before the cache restore, whose fresh staging_dir touch then stays
newer than every source file. Nested repositories (the sbwml nginx
swap inside feeds/packages) are applied after their outer repository,
so the innermost HEAD time wins for paths both track.

Usage: restore-mtime.py <openwrt-source-dir>
"""

import os
import subprocess
import sys
from pathlib import Path

# Build outputs keep their own times; only source repositories reset.
SKIP_TOP = {".git", "bin", "build_dir", "dl", "staging_dir", "tmp"}


def git(repo, *args):
    result = subprocess.run(
        ["git", "-C", str(repo), *args], capture_output=True, check=False
    )
    if result.returncode != 0:
        raise SystemExit(
            f"restore-mtime: git {' '.join(args)} failed in {repo}: "
            f"{result.stderr.decode(errors='replace').strip()}"
        )
    return result.stdout


def discover(root):
    repos = []
    for dirpath, dirnames, _filenames in os.walk(root):
        if Path(dirpath) == root:
            dirnames[:] = [d for d in dirnames if d not in SKIP_TOP]
        else:
            dirnames[:] = [d for d in dirnames if d != ".git"]
        if (Path(dirpath) / ".git").exists():
            repos.append(Path(dirpath))
    # Outer first: a nested repository must overwrite the outer times
    # for paths the outer repository still tracks (the nginx swap).
    return sorted(
        repos, key=lambda p: (len(p.relative_to(root).parts), str(p))
    )


def restore(repo, root):
    stamp = int(git(repo, "log", "-1", "--format=%ct", "HEAD"))
    dirs = {repo}
    count = 0
    for raw in git(repo, "ls-files", "-z").split(b"\0"):
        if not raw:
            continue
        path = repo / os.fsdecode(raw)
        try:
            # Never follow: a tracked symlink keeps its target's time.
            os.utime(path, (stamp, stamp), follow_symlinks=False)
        except FileNotFoundError:
            # Tracked path replaced away (nginx swap); never recreate it.
            continue
        count += 1
        parent = path.parent
        while parent not in dirs and parent != repo.parent:
            dirs.add(parent)
            parent = parent.parent
    for directory in dirs:
        try:
            os.utime(directory, (stamp, stamp), follow_symlinks=False)
        except FileNotFoundError:
            continue
    label = repo.relative_to(root)
    print(f"mtime {label if str(label) != '.' else '.'}: "
          f"{count} files @ {stamp}")
    return stamp


def restore_feed_links(root, stamp):
    # package/feeds symlinks are generated, not tracked; pin the links
    # themselves without following them into the feed repositories.
    links = root / "package" / "feeds"
    if not links.is_dir():
        return
    for dirpath, dirnames, filenames in os.walk(links):
        for name in dirnames + filenames:
            os.utime(Path(dirpath) / name, (stamp, stamp),
                     follow_symlinks=False)
        os.utime(dirpath, (stamp, stamp), follow_symlinks=False)


def main(argv):
    if len(argv) != 2:
        raise SystemExit("usage: restore-mtime.py <openwrt-source-dir>")
    root = Path(argv[1]).resolve()
    repos = discover(root)
    if root not in repos:
        raise SystemExit(f"restore-mtime: {root} is not a git repository")
    root_stamp = None
    for repo in repos:
        stamp = restore(repo, root)
        if repo == root:
            root_stamp = stamp
    restore_feed_links(root, root_stamp)


if __name__ == "__main__":
    main(sys.argv)
