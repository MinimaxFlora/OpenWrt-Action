# Contributing

Thanks for helping improve OpenWrt-Action. This repository is a build
pipeline: GitHub Actions workflows, shell scripts, one firmware diffconfig,
and documentation. It does not contain OpenWrt source code.

## Before you start

- Read [`docs/ai-quickstart.md`](docs/ai-quickstart.md) for the repository map
  and hard constraints, and [`AGENTS.md`](AGENTS.md) for the rules that must
  not be broken.
- Search [existing issues](https://github.com/MinimaxFlora/OpenWrt-Action/issues)
  before opening a new one.
- Firmware compilation is manual only. Do not add automatic triggers to the
  build workflow, and do not trigger a build to test a pull request unless
  the maintainer asks for one.
- Kernel and package requests belong in
  [MinimaxFlora/openwrt](https://github.com/MinimaxFlora/openwrt), not here.

## Development

- Keep workflow files orchestration-only; put logic in `scripts/`.
- Pass cleanup workflow inputs to shell through `env:`, never by
  interpolating them into `run:` scripts.
- `config/x86_64.config` is the only firmware config source, including the
  fixed testing-kernel and all-packages switches.
- Comments are English only, one line, explaining why.
- Update all five READMEs together when user-facing behavior changes, keeping
  the same section order in every language.
- Keep action references on their latest major tags; Dependabot proposes
  updates weekly.

## Verification

Run the full local QC suite before opening a pull request:

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```

The QC workflow runs the same checks on every push and pull request. It never
compiles firmware.
