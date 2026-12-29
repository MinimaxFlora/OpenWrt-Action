# Documentation

OpenWrt-Action builds OpenWrt x86_64, Ruijie X60 New (mediatek/filogic), and qualcommax/ipq60xx devices (five 6 MiB-kernel devices plus the other 19) firmware manually on GitHub Actions.
These documents describe the pipeline for maintainers and contributors.

| Document | Contents |
| --- | --- |
| [`ai-quickstart.md`](ai-quickstart.md) | Repository map and hard constraints for agents. |
| [`architecture.md`](architecture.md) | Build chain and design decisions. |
| [`build.md`](build.md) | How to start a build. |
| [`config.md`](config.md) | Diffconfig rules. |
| [`release.md`](release.md) | Artifacts, release naming, and cleanup. |
| [`troubleshooting.md`](troubleshooting.md) | Common failures and fixes. |
| [`pitfalls.md`](pitfalls.md) | Known traps, proven root causes, and unverified hypotheses. Read before changing workflows, caches, config, or releases. |

## Maintenance rules

- Firmware compilation is manual only; pushing must never compile firmware.
- `config/x86_64.config`, `config/mediatek_filogic.config`, and `config/qualcommax_ipq60xx_6m.config`, `config/qualcommax_ipq60xx.config` are the per-device config sources.
- All targets publish signed kmods into the one shared accumulating `kmod-snapshot` release (target-prefixed assets, only added or same-name replaced, old kernels never deleted) and merge into one shared OTA index.
- User-facing changes update all five READMEs together.
- Comments are English only and explain why.
- Run `bash tests/run.sh` plus the QC linters before pushing.
