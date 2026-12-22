<p align="center">
  <img src="assets/banner.jpg" alt="OpenWrt-Action" width="100%">
</p>

<p align="center">
  GitHub Actions에서 OpenWrt x86_64 펌웨어를 수동으로 빌드합니다. 기본값은 7.4 테스트 커널입니다.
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
  <a href="README_zh.md">简体中文</a> · <a href="README_zh_TW.md">繁體中文</a> · <a href="README.md">English</a> · <a href="README_ja.md">日本語</a> · 한국어
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/releases">다운로드</a> ·
  <a href="https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml">빌드</a> ·
  <a href="docs/README.md">문서</a>
</p>

## 주요 특징

- 수동 빌드 전용: 코드를 푸시해도 펌웨어는 컴파일되지 않으며, 자동으로 실행되는 것은 품질 검사 워크플로뿐입니다.
- `ubuntu-26.04` 러너에서 `MinimaxFlora/openwrt`의 x86_64 펌웨어를 빌드하며, 기본값으로 `kernel-7.4` 브랜치와 7.4 테스트 커널을 사용합니다.
- 설정의 단일 정보 출처는 diffconfig인 `config/x86_64.config`이며, 빌드 스위치는 워크플로 입력에서 주입됩니다.
- ccache와 다운로드 캐시는 소스 참조, 소스 커밋, 설정 해시로 정확히 키가 지정되고 접두사 폴백이 있습니다.
- 모든 릴리스에는 접두사가 붙은 펌웨어 이미지, 매니페스트, 확장된 `.config`, 다운로드 후 바로 검증할 수 있는 `sha256sums`가 포함됩니다.
- 별도의 정리 워크플로가 오래된 릴리스와 실행 기록을 삭제하며, 기본값은 드라이런입니다.

## 빌드 방법

1. [Actions 탭](https://github.com/MinimaxFlora/OpenWrt-Action/actions/workflows/build.yml)을 열고 **Build OpenWrt x86_64**를 선택합니다.
2. **Run workflow**를 클릭합니다.
3. 필요하면 입력을 조정합니다. 기본값은 `kernel-7.4` 브랜치를 7.4 테스트 커널로 빌드하고 릴리스를 게시합니다.
4. 실행이 끝날 때까지 기다린 뒤 아티팩트나 릴리스 자산을 다운로드합니다.

쓰기 권한이 있는 유지 관리자만 빌드를 시작할 수 있습니다. 직접 빌드하려면 이 저장소를 포크하세요.

## 입력

| 입력 | 형식 | 기본값 | 설명 |
| --- | --- | --- | --- |
| `source_ref` | 문자열 | `kernel-7.4` | 빌드할 `MinimaxFlora/openwrt`의 브랜치, 태그 또는 참조입니다. |
| `testing_kernel` | 불리언 | `true` | 기본 6.18 커널 대신 7.4 테스트 커널(`CONFIG_TESTING_KERNEL=y`)을 빌드합니다. |
| `all_kmods` | 불리언 | `false` | 모든 커널 모듈(`CONFIG_ALL_KMODS=y`)을 빌드합니다. |
| `all_nonshared` | 불리언 | `false` | 모든 비공유 패키지(`CONFIG_ALL_NONSHARED=y`)를 빌드합니다. |
| `publish_release` | 불리언 | `true` | 빌드 성공 후 GitHub 릴리스를 게시합니다. |

## 설정

펌웨어를 변경하려면 `config/x86_64.config`를 편집하세요. 이는 diffconfig이며 `make defconfig`가 소스 기본값에 대해 확장하므로, 기본값과 다른 항목만 적습니다. 기본 설정은 x86_64 범용 대상, 간체 중국어가 포함된 LuCI, 512 MB 루트 파일 시스템 파티션을 선택합니다.

`CONFIG_TESTING_KERNEL`, `CONFIG_ALL_KMODS`, `CONFIG_ALL_NONSHARED`를 설정 파일에 고정으로 쓰지 마세요. `scripts/prepare-config.sh`가 워크플로 입력에서 주입하고 `defconfig` 후 `CONFIG_TARGET_x86_64=y`(테스트 커널이 켜져 있으면 `CONFIG_LINUX_7_4=y`도)를 검증합니다. 자세한 내용은 [docs/config.md](docs/config.md)를 참고하세요.

## 아티팩트와 릴리스

각 빌드는 `openwrt-x86-64-<날짜>-kernel-<버전>` 아티팩트를 업로드하고(14일 보관), `publish_release`가 켜져 있으면 `x86_64-<날짜>-kernel-<버전>` 태그의 릴리스도 게시합니다. 날짜는 Asia/Shanghai 시간입니다. 내부 파일에도 같은 접두사가 붙습니다. 예: `openwrt-x86-64-2026.12.22-1030-kernel-7.4-openwrt-x86-64-generic-squashfs-combined-efi.img.gz`.

플래싱 전에 다운로드를 검증하세요.

```sh
sha256sum -c *sha256sums
```

UEFI 부팅에는 `combined-efi` 이미지를, 레거시 BIOS 부팅에는 일반 `combined` 이미지를 사용하세요. 업스트림 기본 LAN 주소는 `192.168.1.1`입니다. 먼저 설정을 백업하세요. 플래싱은 본인 책임입니다.

## 정리

**Cleanup** 워크플로는 수동 전용이며 기본값이 드라이런이라 첫 실행에서는 삭제 대상만 출력합니다. 최신 릴리스 10개를 유지하고 30일보다 오래된 완료 실행 기록을 삭제합니다(각 워크플로의 최신 10개는 항상 유지). 시작할 때 `keep_releases`, `keep_run_days`, `dry_run`을 조정할 수 있습니다.

## 동작 방식

빌드는 먼저 디스크 공간을 확보하고(`sbwml/actions@free-disk`. 병합된 볼륨을 작업 공간에 마운트하므로 체크아웃보다 먼저 실행합니다), 이 저장소를 체크아웃하고, LLVM을 설치하고(`sbwml/actions@install-llvm`), 러너 기본 apt 소스에서 빌드 의존성을 설치하고, OpenWrt 소스를 클론하고, 캐시를 복원하고, feeds를 업데이트하고, 설정을 준비·검증하고, 소스를 다운로드하고, 컴파일하고(실패 시 단일 스레드 상세 출력으로 자동 재시도), 마지막으로 정리, 업로드, 선택적 게시를 수행합니다. 전체 흐름과 설계 결정은 [docs/architecture.md](docs/architecture.md)를 참고하세요.

## 문서

- [docs/README.md](docs/README.md) — 문서 색인
- [docs/build.md](docs/build.md) — 입력과 빌드 절차
- [docs/config.md](docs/config.md) — diffconfig와 빌드 스위치
- [docs/release.md](docs/release.md) — 아티팩트, 릴리스, 정리
- [docs/troubleshooting.md](docs/troubleshooting.md) — 흔한 실패와 해결 방법

## 자주 묻는 질문

**코드를 푸시해도 펌웨어가 빌드되지 않는 이유는 무엇인가요?**
전체 빌드에는 몇 시간이 걸리므로 컴파일은 의도적인 수동 작업으로 두었습니다. 푸시에서는 빠른 품질 검사만 실행됩니다.

**7.4 대신 기본 6.18 커널을 빌드하려면 어떻게 하나요?**
워크플로를 시작할 때 `testing_kernel`을 끄세요. x86 대상의 기본 커널은 6.18이며 7.4는 테스트 커널입니다.

**패키지는 어디에서 추가하나요?**
`config/x86_64.config`에 `CONFIG_PACKAGE_<이름>=y`를 추가하거나, `all_kmods` / `all_nonshared`를 켜서 설치 가능한 모든 패키지를 생성하는 빌드로 만드세요.

**라우터 등 다른 대상도 빌드할 수 있나요?**
아니요. 이 저장소는 의도적으로 x86_64 전용이며 설정, 스크립트, 릴리스 이름이 모두 그 대상을 전제로 합니다.

## 감사의 말

- 디스크 확보와 LLVM 설치 액션을 제공하는 [sbwml/actions](https://github.com/sbwml/actions).
- 캐시 키와 보존 정리 등 빌드 워크플로 아이디어를 제공하는 [ophub](https://github.com/ophub)와 [VIKINGYFY](https://github.com/VIKINGYFY).
- 펌웨어 자체를 제공하는 [OpenWrt](https://openwrt.org/) 프로젝트와 기여자들.

## 라이선스

이 저장소는 [MIT 라이선스](LICENSE)를 따릅니다. OpenWrt, 그 feeds, 펌웨어 안의 패키지는 각자의 라이선스를 유지합니다. 여기서 MIT 라이선스는 이 저장소의 워크플로, 스크립트, 설정, 문서에만 적용됩니다. 펌웨어 플래싱은 본인 책임입니다.
