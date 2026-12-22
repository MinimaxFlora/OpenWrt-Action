# Security Policy

## Supported versions

Only the latest release is supported. Firmware is rebuilt manually from
`MinimaxFlora/openwrt`; fixes land by publishing a new release, not by
patching old ones. If you run an older build, upgrade to the newest release
before reporting a problem.

## Reporting a vulnerability

Please report security issues privately through
[GitHub Security Advisories](https://github.com/MinimaxFlora/OpenWrt-Action/security/advisories/new)
instead of opening a public issue. Include the release tag or workflow run,
the affected file or step, and steps to reproduce. Do not include tokens,
passwords, or subscription URLs in a report.

## Token permissions

Workflows request the minimum `GITHUB_TOKEN` permissions they need:

| Workflow | Permissions | Why |
| --- | --- | --- |
| `build.yml` | `contents: write` | Publish the firmware release. |
| `cleanup.yml` | `contents: write`, `actions: write` | Delete old releases and workflow runs. |
| `qc.yml` | `contents: read` | Lint and test only. |

No workflow uses `write-all`, and no personal access token is stored in this
repository. Cleanup workflow inputs reach shell only through `env:` variables, so a
crafted input cannot inject shell commands.

## Third-party actions

The build relies on one third-party action
(`softprops/action-gh-release`) plus the official `actions/*` actions.
The free-disk and LLVM install steps are inlined in `build.yml` (adapted
from sbwml/actions, MIT); the LLVM tarball is downloaded from the
sbwml/openwrt-llvm-toolchain releases, so treat bumping that version as a
security-sensitive change too. These run with the workflow token, so treat
adding or changing an action reference as a security-sensitive change:
prefer well-known publishers, keep tags current via Dependabot, and review
what a new action does before merging. Cleanup deliberately uses the `gh`
CLI instead of a third-party deletion action.

## Firmware

This repository only compiles firmware; it does not audit OpenWrt itself.
OpenWrt and its feeds keep their own licenses and security processes. Verify
downloads with the published `sha256sums` file, and flash at your own risk.
