#!/usr/bin/env python3
"""Reset source mtimes to each file's last-commit time.

OpenWrt stamp names hash `find <dir> -type f -printf "%p%T@"`, so fresh
clone checkout times rename every prepared stamp and a restored GHCR
cache rebuilds tools/toolchain anyway. Per-file commit times (the
smallprogram Git Restore Mtime approach) keep stamp names stable across
checkouts and invalidate only the directories a commit actually
touched, so a source update no longer forces a toolchain-cache
rebuild. That needs commit history: build.sh clones blobless
(--filter=blob:none), whose commit/tree objects are all `git log
--name-only` reads, so no historical blobs are downloaded. See
docs/pitfalls.md.

Runs after clone-extra-packages.sh, so its sed/curl edits are covered
(the edited files are tracked, so their commit times stay
deterministic), and before the cache restore, whose fresh staging_dir
touch then stays newer than every source file. Nested repositories
(the sbwml nginx swap inside feeds/packages) are applied after their
outer repository, so the innermost times win for paths both track.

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


def last_commit_times(repo, tracked):
    """Map each tracked path to its newest commit time, newest first.

    Committer time, not author time: a cherry-picked change must move
    the mtime even when its author date is old. The log scan stops as
    soon as every tracked file has been seen, so untouched ancient
    files are the only reason to walk deep history.
    """
    times = {}
    remaining = set(tracked)
    proc = subprocess.Popen(
        # The \x01 marker keeps digit-only filenames unambiguous.
        ["git", "-C", str(repo), "log", "--format=%x01%ct", "--name-only",
         "--no-renames", "-z"],
        stdout=subprocess.PIPE,
    )
    stamp = None
    first_in_commit = False
    buffer = b""
    try:
        while remaining:
            chunk = proc.stdout.read(65536)
            if not chunk:
                break
            buffer += chunk
            *tokens, buffer = buffer.split(b"\0")
            for token in tokens:
                if token.startswith(b"\x01"):
                    stamp = int(token[1:])
                    first_in_commit = True
                    continue
                # The first path of a commit carries a leading newline.
                if first_in_commit and token.startswith(b"\n"):
                    token = token[1:]
                first_in_commit = False
                path = os.fsdecode(token)
                if path in remaining:
                    times[path] = stamp
                    remaining.discard(path)
                    if not remaining:
                        break
    finally:
        proc.stdout.close()
        proc.terminate()
        proc.wait()
    return times


def restore(repo, root):
    tracked = [
        os.fsdecode(raw)
        for raw in git(repo, "ls-files", "-z").split(b"\0")
        if raw
    ]
    head = int(git(repo, "log", "-1", "--format=%ct", "HEAD"))
    times = last_commit_times(repo, tracked)
    # Files no commit names (shallow clone, merge-only add) keep the
    # old whole-repository behaviour instead of checkout time.
    dir_times = {}
    count = 0
    for rel in tracked:
        stamp = times.get(rel, head)
        path = repo / rel
        try:
            # Never follow: a tracked symlink keeps its target's time.
            os.utime(path, (stamp, stamp), follow_symlinks=False)
        except FileNotFoundError:
            # Tracked path replaced away (nginx swap); never recreate it.
            continue
        count += 1
        parent = path.parent
        while parent != repo.parent:
            if stamp > dir_times.get(parent, 0):
                dir_times[parent] = stamp
            if parent == repo:
                break
            parent = parent.parent
    # Deepest first: setting a child must not move its parent again.
    for directory in sorted(dir_times, key=lambda p: -len(p.parts)):
        try:
            os.utime(directory, (dir_times[directory],) * 2,
                     follow_symlinks=False)
        except FileNotFoundError:
            continue
    label = repo.relative_to(root)
    print(f"mtime {label if str(label) != '.' else '.'}: "
          f"{count} files, per-file commit times")
    return head


def restore_feed_links(root, head):
    # package/feeds symlinks are generated, not tracked; pin each link
    # to its target directory's restored time without following it.
    links = root / "package" / "feeds"
    if not links.is_dir():
        return
    dir_times = {}
    for dirpath, dirnames, filenames in os.walk(links):
        for name in dirnames + filenames:
            path = Path(dirpath) / name
            if path.is_symlink():
                try:
                    stamp = int(os.stat(path).st_mtime)
                except FileNotFoundError:
                    stamp = head
                os.utime(path, (stamp, stamp), follow_symlinks=False)
            else:
                stamp = head
            parent = path.parent
            while parent != links.parent:
                if stamp > dir_times.get(parent, 0):
                    dir_times[parent] = stamp
                if parent == links:
                    break
                parent = parent.parent
    for directory in sorted(dir_times, key=lambda p: -len(p.parts)):
        stamp = dir_times[directory]
        os.utime(directory, (stamp, stamp), follow_symlinks=False)


def main(argv):
    if len(argv) != 2:
        raise SystemExit("usage: restore-mtime.py <openwrt-source-dir>")
    root = Path(argv[1]).resolve()
    repos = discover(root)
    if root not in repos:
        raise SystemExit(f"restore-mtime: {root} is not a git repository")
    head = None
    for repo in repos:
        stamp = restore(repo, root)
        if repo == root:
            head = stamp
    restore_feed_links(root, head)


if __name__ == "__main__":
    main(sys.argv)
