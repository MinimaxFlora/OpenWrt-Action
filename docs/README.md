# Documentation

OpenWrt-Action builds OpenWrt x86_64 firmware manually on GitHub Actions.
These documents describe the pipeline for maintainers and contributors.

| Document | Contents |
| --- | --- |
| [`ai-quickstart.md`](ai-quickstart.md) | Repository map and hard constraints for agents. |
| [`architecture.md`](architecture.md) | Build chain and design decisions. |
| [`build.md`](build.md) | Workflow inputs and how to start a build. |
| [`config.md`](config.md) | Diffconfig rules and build switches. |
| [`release.md`](release.md) | Artifacts, release naming, and cleanup. |
| [`troubleshooting.md`](troubleshooting.md) | Common failures and fixes. |

## Maintenance rules

- Firmware compilation is manual only; pushing must never compile firmware.
- `config/x86_64.config` is the single firmware config source.
- User-facing changes update all five READMEs together.
- Comments are English only and explain why.
- Run `bash tests/run.sh` plus the QC linters before pushing.
