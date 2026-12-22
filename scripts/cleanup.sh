#!/usr/bin/env bash
# Retention is enforced with the gh CLI so no third-party cleanup action
# needs write access to releases or workflow runs.
set -euo pipefail

keep_releases="${KEEP_RELEASES:-10}"
keep_run_days="${KEEP_RUN_DAYS:-30}"
dry_run="${DRY_RUN:-false}"
keep_runs_per_workflow=10

# Invalid retention values must never turn into a mass deletion.
for pair in "KEEP_RELEASES=$keep_releases" "KEEP_RUN_DAYS=$keep_run_days"; do
    if [[ ! "${pair#*=}" =~ ^[0-9]+$ ]]; then
        echo "error: ${pair%%=*} must be a natural number, got: ${pair#*=}" >&2
        exit 1
    fi
done
case "$dry_run" in
true | false) ;;
*)
    echo "error: DRY_RUN must be true or false, got: $dry_run" >&2
    exit 1
    ;;
esac
if [[ -z "${GH_TOKEN:-}" ]]; then
    echo "error: GH_TOKEN is required (the workflow passes github.token)" >&2
    exit 1
fi
if [[ -z "${GITHUB_REPOSITORY:-}" ]]; then
    echo "error: GITHUB_REPOSITORY is required (owner/repo)" >&2
    exit 1
fi

echo "cleanup: keep_releases=$keep_releases keep_run_days=$keep_run_days dry_run=$dry_run"

# The fixed x86_64 release is the current firmware and is never pruned;
# other releases beyond the newest N are deleted together with their tags.
release_tags="$(
    gh release list --repo "$GITHUB_REPOSITORY" --limit 200 \
        --json tagName,createdAt |
        KEEP_RELEASES="$keep_releases" python3 -c '
import json, os, sys
releases = json.load(sys.stdin)
releases.sort(key=lambda r: r["createdAt"], reverse=True)
others = [r for r in releases if r["tagName"] != "x86_64"]
for release in others[int(os.environ["KEEP_RELEASES"]):]:
    print(release["tagName"])
'
)"
while IFS= read -r tag; do
    [[ -n "$tag" ]] || continue
    if [[ "$dry_run" == "true" ]]; then
        echo "[dry-run] would delete release $tag"
    else
        echo "deleting release $tag"
        gh release delete "$tag" --repo "$GITHUB_REPOSITORY" --yes --cleanup-tag
    fi
done <<<"$release_tags"

# Runs are pruned by age, but each workflow keeps its newest runs so recent
# history survives even when builds are infrequent.
run_ids="$(
    gh api --paginate \
        "repos/${GITHUB_REPOSITORY}/actions/runs?status=completed&per_page=100" \
        --jq '.workflow_runs[] | [.id, .workflow_id, .created_at] | @tsv' |
        KEEP_RUN_DAYS="$keep_run_days" \
            KEEP_RUNS_PER_WORKFLOW="$keep_runs_per_workflow" \
            CURRENT_RUN_ID="${GITHUB_RUN_ID:-}" python3 -c '
import os, sys
from datetime import datetime, timedelta, timezone

cutoff = datetime.now(timezone.utc) - timedelta(days=int(os.environ["KEEP_RUN_DAYS"]))
keep = int(os.environ["KEEP_RUNS_PER_WORKFLOW"])
current = os.environ.get("CURRENT_RUN_ID", "")
by_workflow = {}
for line in sys.stdin:
    parts = line.rstrip("\n").split("\t")
    if len(parts) != 3:
        continue
    run_id, workflow_id, created_at = parts
    by_workflow.setdefault(workflow_id, []).append((created_at, run_id))
for runs in by_workflow.values():
    runs.sort(reverse=True)
    for created_at, run_id in runs[keep:]:
        created = datetime.fromisoformat(created_at.replace("Z", "+00:00"))
        if created < cutoff and run_id != current:
            print(run_id)
'
)"
while IFS= read -r run_id; do
    [[ -n "$run_id" ]] || continue
    if [[ "$dry_run" == "true" ]]; then
        echo "[dry-run] would delete workflow run $run_id"
    else
        echo "deleting workflow run $run_id"
        gh api -X DELETE "repos/${GITHUB_REPOSITORY}/actions/runs/${run_id}"
    fi
done <<<"$run_ids"

echo "cleanup finished"
