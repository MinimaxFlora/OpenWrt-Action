<p align="center">
  <img src="assets/banner.jpg" alt="OpenWrt-Action" width="100%">
</p>

<p align="center">
  GitHub Actions에서 OpenWrt x86_64, Ruijie X60 New, qualcommax/ipq60xx 펌웨어(6 MiB 커널 파티션 장치 5대 또는 나머지 ipq60xx 장치 19대)를 수동으로 빌드합니다. 기본 7.4 커널을 사용합니다.
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml"><img src="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml/badge.svg" alt="빌드"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/qc.yml"><img src="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/qc.yml/badge.svg" alt="품질 검사"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases"><img src="https://img.shields.io/github/v/release/MinimaxFlora/OpenWrt-Action" alt="릴리스"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases"><img src="https://img.shields.io/github/downloads/MinimaxFlora/OpenWrt-Action/total" alt="다운로드 수"></a>
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/stargazers"><img src="https://img.shields.io/github/stars/MinimaxFlora/OpenWrt-Action" alt="스타"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/MinimaxFlora/OpenWrt-Action" alt="라이선스"></a>
</p>

<p align="center">
  <a href="README.md">简体中文</a> · <a href="README_zh_TW.md">繁體中文</a> · <a href="README_en.md">English</a> · <a href="README_ja.md">日本語</a> · 한국어
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases">다운로드</a> ·
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml">빌드</a> ·
  <a href="docs/README.md">문서</a>
</p>

## ✨ 주요 특징

- 수동 빌드 전용: 코드를 푸시해도 펌웨어는 컴파일되지 않으며, 자동으로 실행되는 것은 품질 검사 워크플로뿐입니다.
- `ubuntu-26.04` 러너에서 `zerowrt/zerowrt`의 `zerowrt-25.12` 브랜치 x86_64, Ruijie X60 New(mediatek/filogic) 또는 qualcommax/ipq60xx 펌웨어를 그 기본 7.4 커널로 빌드합니다. 워크플로를 시작할 때 아키텍처를 선택하며 qualcommax_ipq60xx_6m은 6 MiB 커널 파티션 장치 5대(JDCloud RE-CS-02/RE-CS-07/RE-SS-01, Link NN6000 v1/v2)를, qualcommax_ipq60xx는 나머지 ipq60xx 장치 19대를 한 번에 빌드합니다.
- 설정 정보 출처는 장치별 diffconfig(`config/x86_64.config`, `config/mediatek_filogic.config`, `config/qualcommax_ipq60xx_6m.config`, `config/qualcommax_ipq60xx.config`)이며, `CONFIG_ALL_KMODS=y`와 `CONFIG_ALL_NONSHARED=y`를 포함합니다.
- 캐시는 GHCR의 미리 빌드된 툴체인 이미지 하나뿐이며, MinimaxFlora/zerowrt_cache가 만듭니다. `actions/cache`를 쓰지 않아 저장소 10 GB 캐시 한도에 걸리지 않습니다. 복원 전에 소스 mtime을 각 파일의 마지막 커밋 시간으로 되돌리므로 stamp 이름이 체크아웃 시간이 아닌 캐시와 일치하고, 소스 업데이트는 건드린 파일만 무효화합니다.
- 모든 빌드는 장치의 고정 릴리스(`x86_64`, `mediatek_filogic` 또는 `qualcommax_ipq60xx`, 태그와 이름 동일)를 게시해 이전 릴리스를 교체하며, 기본 이름의 펌웨어 이미지, 매니페스트, 확장된 `.config`, 다운로드 후 바로 검증할 수 있는 `sha256sums`가 포함됩니다.
- 별도의 정리 워크플로가 오래된 릴리스와 실행 기록을 삭제하며, `x86_64`, `mediatek_filogic`, `qualcommax_ipq60xx`, `uboot`, 공유 `kmod-snapshot` 릴리스는 절대 삭제하지 않습니다.
- 수동 U-Boot 워크플로가 [Yuzhii0718/bl-mt798x-dhcpd](https://github.com/Yuzhii0718/bl-mt798x-dhcpd)에서 모든 MT798x 모델용 FIP와 BL2 이미지를 빌드해 짧아진 자산 이름으로 고정된 `uboot` 릴리스에 게시합니다.

## 🔨 빌드 방법

> [!WARNING]
> **빌드는 수동 전용이며, 코드를 푸시해도 펌웨어는 컴파일되지 않습니다.** 자동으로 실행되는 것은 QC 워크플로뿐입니다. 툴체인 캐시는 [MinimaxFlora/zerowrt_cache](https://github.com/MinimaxFlora/zerowrt_cache)에서 생성하므로, 빌드 전에 해당 아키텍처의 캐시 이미지가 있는지 확인하세요. 없으면 빌드가 즉시 실패합니다.

1. 먼저 해당 장치의 미리 빌드된 툴체인 캐시 이미지가 GHCR에 있는지 확인하세요(`ghcr.io/minimaxflora/x86_64`, `ghcr.io/minimaxflora/mediatek_filogic`, qualcommax 두 변형은 `ghcr.io/minimaxflora/qualcommax` 공유). 이미지는 [MinimaxFlora/zerowrt_cache](https://github.com/MinimaxFlora/zerowrt_cache)의 toolchain 워크플로가 만듭니다. 툴체인, gcc, 설정이 바뀔 때만 그쪽에서 다시 실행하면 됩니다. 펌웨어 빌드는 커널 vermagic가 바뀔 때마다 서명된 커널 모듈을 게시합니다. 두 장치 모두 target 접두사가 붙은 아카이브(`x86_64-7.4-<vermagic>-r1.tar.gz` / `mediatek_filogic-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx_6m-7.4-<vermagic>-r1.tar.gz` / `qualcommax_ipq60xx-7.4-<vermagic>-r1.tar.gz`)를 공유되며 누적되는 하나의 `kmod-snapshot` 릴리스에 추가합니다(추가 또는 같은 이름 교체만 하며, 이전 커널 자산은 절대 삭제하지 않습니다). https://kmod.tatalvpai.vip/x86_64/와 https://kmod.tatalvpai.vip/mediatek_filogic/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx_6m/ / https://kmod.tatalvpai.vip/qualcommax_ipq60xx/로 동기화되며, 자기 장치 항목을 공유 OTA 인덱스 https://api.tatalvpai.vip/openwrt-25.12.json에 병합합니다(다른 장치 항목은 지워지지 않습니다). **Debug package**는 단일 패키지를 상세 빌드해 정확한 오류를 보여줍니다.
2. [Actions 탭](https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml)을 열고 **Build OpenWrt**를 선택하고 `x86_64` 또는 `mediatek_filogic` 또는 `qualcommax_ipq60xx_6m` / `qualcommax_ipq60xx`를 고릅니다.
3. **Run workflow**를 클릭합니다.
4. 실행이 끝날 때까지 기다린 뒤 선택한 장치의 아티팩트나 릴리스 자산을 다운로드합니다. 소스 브랜치와 커널은 고정되어 있습니다.

로컬 빌드: `bash build.sh x86_64` 또는 `bash build.sh mediatek_filogic`, or `bash build.sh qualcommax_ipq60xx_6m` / `bash build.sh qualcommax_ipq60xx` (`BUILD_SKIP_CACHE=1`이면 GHCR 캐시 복원 건너뜀).

쓰기 권한이 있는 유지 관리자만 빌드를 시작할 수 있습니다. 직접 빌드하려면 이 저장소를 포크하세요.

> [!IMPORTANT]
> **BTF는 펌웨어에 포함되지 않습니다.** dae / honk 사용자는 별도의 `vmlinux-btf` apk를 직접 다운로드해 설치하세요. kmod 피드는 변형별로 분리되어 6m 기기는 전용 `qualcommax_ipq60xx_6m`을 사용하며, 표준 `qualcommax_ipq60xx`과 섞어 쓰지 않습니다.

## ⚙️ 설정

펌웨어를 변경하려면 `config/x86_64.config`, `config/mediatek_filogic.config`, `config/qualcommax_ipq60xx_6m.config` 또는 `config/qualcommax_ipq60xx.config`를 편집하세요. 이는 diffconfig이며 `make defconfig`가 소스 기본값에 대해 확장하므로, 기본값과 다른 항목만 적습니다. 기본 설정은 x86_64 범용 대상, 간체 중국어가 포함된 LuCI, 944 MB 루트 파일 시스템 파티션을 선택합니다.

고정 스위치 `CONFIG_ALL_KMODS=y`와 `CONFIG_ALL_NONSHARED=y`는 설정 파일 자체에 들어 있습니다. `scripts/prepare-config.sh`는 `defconfig` 후 `CONFIG_TARGET_x86_64=y`와 `CONFIG_LINUX_7_4=y`를 검증합니다. 자세한 내용은 [docs/config.md](docs/config.md)를 참고하세요.

## 📦 아티팩트와 릴리스

각 빌드는 장치 아티팩트를 업로드하고(14일 보관), 태그와 이름이 모두 장치 이름(`x86_64`, `mediatek_filogic` 또는 `qualcommax_ipq60xx`)인 릴리스를 게시합니다. 게시 전에 이전 릴리스와 태그를 삭제하므로 자산이 쌓이지 않습니다. 파일은 기본 빌드 이름을 유지합니다. 예: `zerowrt-x86-64-generic-squashfs-combined-efi.img.gz`.

플래싱 전에 다운로드를 검증하세요.

```sh
sha256sum -c *sha256sums
```

UEFI 부팅에는 `combined-efi` 이미지를, 레거시 BIOS 부팅에는 일반 `combined` 이미지를 사용하세요. 기본 LAN 주소는 `10.0.0.1`입니다. 먼저 설정을 백업하세요. 플래싱은 본인 책임입니다.

> [!CAUTION]
> **플래싱하면 기기가 벽돌이 될 수 있습니다.** 먼저 설정을 백업하고 모델과 이미지를 정확히 맞추세요. 6m 5종과 표준 19종 이미지는 서로 사용할 수 없고, x86 UEFI / 레거시 BIOS 이미지도 호환되지 않습니다.

## 🧱 U-Boot

**Build U-Boot** 워크플로는 수동 전용이며, [Yuzhii0718/bl-mt798x-dhcpd](https://github.com/Yuzhii0718/bl-mt798x-dhcpd)의 `master` 브랜치에서 고정 매개변수(버전 2025, 기본 변형, bootstrap 페일세이프 테마, `MULTI_LAYOUT`와 `FIXED_MTDPARTS` 활성화, 빌드 로그 저장, BL2 이미지 복사)로 모든 MT798x 모델용 FIP와 BL2 이미지를 빌드합니다. 고정된 `uboot` 릴리스(태그와 이름 동일)를 게시해 이전 릴리스를 교체하며, 자산 이름에서는 업스트림의 버전, 작성자, md5, 타임스탬프 부분을 제거합니다. 예: `fip-mt7981_comfast_cf-wr632ax_dhcpd-fixed-parts-multi-layout.bin`. U-Boot를 플래싱하기 전에 업스트림 README를 읽으세요. 플래싱은 본인 책임입니다.

> [!CAUTION]
> U-Boot를 플래싱하기 전에 업스트림 README를 읽고 공장 파티션을 백업하세요. 모델이 다른 이미지는 부팅 불능의 원인이 됩니다.

## 🧹 정리

**Cleanup** 워크플로는 수동 전용이며 기본적으로 실제로 삭제합니다. 삭제 대상만 출력하려면 `dry_run`을 켜세요. 고정된 `x86_64`, `mediatek_filogic`, `qualcommax_ipq60xx`, `uboot`, `kmod-*` 릴리스(절대 삭제하지 않음)와 별도로 최신 릴리스 10개를 유지하고 30일보다 오래된 완료 실행 기록을 삭제합니다(각 워크플로의 최신 10개는 항상 유지). 시작할 때 `keep_releases`, `keep_run_days`, `keep_runs_per_workflow`, `dry_run`을 조정할 수 있습니다.

## 🔧 동작 방식

빌드는 먼저 디스크 공간을 확보하고(`MinimaxFlora/actions@free-disk`. 병합된 볼륨을 작업 공간에 마운트하므로 체크아웃보다 먼저 실행합니다), 이 저장소를 체크아웃하고, `MinimaxFlora/actions` setup 브랜치로 빌드 의존성과 LLVM 23.0.1을 설치하고, OpenWrt 소스를 클론하고, feeds를 업데이트하고, 소스 mtime을 각 파일의 마지막 커밋 시간으로 되돌리고, GHCR 툴체인 캐시를 복원하고, 설정을 준비·검증하고, 소스를 다운로드하고, 컴파일하고(실패 시 단일 스레드 상세 출력으로 자동 재시도), 마지막으로 정리, 업로드하고 선택한 타깃의 릴리스를 게시합니다(x86_64/mediatek는 이전 릴리스를 교체하고, qualcommax 두 변형은 공유 태그에 추가합니다). vermagic가 바뀐 경우 서명된 커널 모듈 아카이브도 게시하고 공유 OTA 인덱스의 자기 항목을 갱신합니다. 전체 흐름과 설계 결정은 [docs/architecture.md](docs/architecture.md)를 참고하세요.

## 📚 문서

- [docs/README.md](docs/README.md) — 문서 색인
- [docs/build.md](docs/build.md) — 빌드 절차
- [docs/config.md](docs/config.md) — diffconfig 규칙
- [docs/release.md](docs/release.md) — 아티팩트, 릴리스, 정리
- [docs/troubleshooting.md](docs/troubleshooting.md) — 흔한 실패와 해결 방법

## ❓ 자주 묻는 질문

**코드를 푸시해도 펌웨어가 빌드되지 않는 이유는 무엇인가요?**
전체 빌드에는 몇 시간이 걸리므로 컴파일은 의도적인 수동 작업으로 두었습니다. 푸시에서는 빠른 품질 검사만 실행됩니다.

**7.4가 아닌 다른 커널을 빌드하려면 어떻게 하나요?**
설정만으로는 안 됩니다. `zerowrt-25.12` 소스 브랜치에서는 7.4가 기본 커널이며 테스트 커널 스위치가 없습니다. 다른 커널을 쓰려면 포크에서 소스 브랜치와 대상 커널을 바꿔야 합니다. 이 저장소는 항상 7.4를 빌드합니다.

**패키지는 어디에서 추가하나요?**
이미지에 넣을 패키지는 `config/x86_64.config`에 `CONFIG_PACKAGE_<이름>=y`를 추가하세요. 모든 커널 모듈과 비공유 패키지는 이미 설치 가능한 패키지로 빌드됩니다.

**라우터 등 다른 대상도 빌드할 수 있나요?**
x86_64, Ruijie X60 New와 위 qualcommax/ipq60xx 장치만 지원합니다. 다른 대상에는 전용 설정, 캐시 이미지, 릴리스가 필요합니다.

## 🙏 감사의 말

- 디스크 확보, 의존성 설치, LLVM 설치 브랜치를 제공하는 [MinimaxFlora/actions](https://github.com/MinimaxFlora/actions)과 그 참조인 [sbwml/actions](https://github.com/sbwml/actions)(MIT).
- 캐시 키와 보존 정리 등 빌드 워크플로 아이디어를 제공하는 [ophub](https://github.com/ophub)와 [VIKINGYFY](https://github.com/VIKINGYFY).
- 펌웨어 자체를 제공하는 [OpenWrt](https://openwrt.org/) 프로젝트와 기여자들.

## 📄 라이선스

이 저장소는 [MIT 라이선스](LICENSE)를 따릅니다. OpenWrt, 그 feeds, 펌웨어 안의 패키지는 각자의 라이선스를 유지합니다. 여기서 MIT 라이선스는 이 저장소의 워크플로, 스크립트, 설정, 문서에만 적용됩니다. 펌웨어 플래싱은 본인 책임입니다.
