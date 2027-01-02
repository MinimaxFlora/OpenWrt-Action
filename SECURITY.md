# Security Policy

## Supported versions

Only the latest release is supported. Firmware is rebuilt manually from
`zerowrt/zerowrt` (branch `zerowrt-25.12`); fixes land by publishing a new release, not by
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
| `build.yml` + reusable builds | `contents: write`, `packages: read` | Publish firmware/kmod releases and the OTA index; pull the GHCR cache. |
| `debug.yml` | `contents: read`, `packages: read` | Single-package debug build; pull the GHCR cache. |
| `pages.yml` | `contents: read`, `pages: write`, `id-token: write` | Deploy the OTA index to GitHub Pages. |
| `uboot.yml` | `contents: write` | Publish the `uboot` release. |
| `cleanup.yml` | `contents: write`, `actions: write` | Delete old releases and workflow runs. |
| `qc.yml` | `contents: read` | Lint and test only. |

No workflow uses `write-all`, and no personal access token is stored in this
repository. Cleanup workflow inputs reach shell only through `env:` variables, so a
crafted input cannot inject shell commands.

## Third-party actions

The build relies on third-party actions
(`softprops/action-gh-release`, `peter-evans/repository-dispatch`)
plus the official `actions/*` actions and the maintainer's own
`MinimaxFlora/actions` branches (`free-disk`, `openwrt-build-setup`,
`install-llvm`; clang 23.0.1 from the maintainer's
openwrt-llvm-toolchain fork), so treat changing those references or
bumping that version as a security-sensitive change too. These run with the workflow token, so treat
adding or changing an action reference as a security-sensitive change:
prefer well-known publishers, keep tags current via Dependabot, and review
what a new action does before merging. Cleanup deliberately uses the `gh`
CLI instead of a third-party deletion action.

## Firmware

This repository only compiles firmware; it does not audit OpenWrt itself.
OpenWrt and its feeds keep their own licenses and security processes. Verify
downloads with the published `sha256sums` file, and flash at your own risk.
