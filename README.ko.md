# 먼산 (meonsan)

[English](README.md) | **한국어**

**개발자에게 중요한 눈 건강, 20-20-20 규칙으로 지켜보세요.**

20분마다, 20초 동안, 6m(20피트) 이상 떨어진 곳을 바라보게 해 주는 macOS 알리미입니다.
기다리는 동안 메모리를 1바이트도 쓰지 않습니다. 기다리는 동안에는 프로세스 자체가 없기 때문입니다.

<p align="center"><img src="docs/notice.png" width="300" alt="먼 산 볼 시간 알림창"></p>

```sh
curl -fsSL https://raw.githubusercontent.com/plzfday/meonsan/main/install.sh | sh
```

터미널에 한 줄 붙여 넣으면 끝입니다. 20분 뒤 첫 알림이 뜹니다.
알림 문구는 시스템 언어에 따라 한국어나 영어로 나옵니다.

## 왜 필요한가

모니터를 오래 보면 눈은 가까운 거리에 초점을 고정한 채 깜빡임도 줄어듭니다.
20-20-20 규칙은 이걸 끊어 주는 가장 간단한 습관입니다.

영국 Aston 대학교 연구팀은 증상이 있는 컴퓨터 사용자 29명에게 2주 동안 20-20-20 알림을 보냈습니다.
디지털 눈 피로와 안구건조 증상이 줄었습니다.
그런데 알림을 끄고 1주가 지나자 개선 효과가 사라졌습니다.[^1]

결국 규칙을 아는 것만으로는 부족하고, 알림이 **계속 켜져 있어야** 효과가 유지된다는 뜻입니다.
그래서 먼산은 하루 종일, 1년 내내 켜 둬도 부담 없는 것을 1순위 목표로 삼았습니다.

## 특징

- **대기 중 리소스 0.** 상주하는 프로세스, 메뉴바 아이콘, 백그라운드 타이머가 없습니다. macOS에 원래 떠 있는 `launchd`가 20분마다 깨워 줍니다.
- **33KB, 손으로 쓴 arm64 어셈블리.** 실행 파일 하나가 하는 일의 전부입니다. 깨어나서 알림을 띄우고 곧바로 종료합니다. 보통 0.01초 안에 끝나고, 처음 한 번 디스크에서 불러올 때도 0.3초를 넘지 않았습니다.
- **알아서 닫히는 창.** 알림창은 정확히 20초 뒤 사라집니다. 창이 닫히면 다시 화면을 보면 됩니다. 버튼을 누를 필요가 없습니다.
- **자리에 없으면 조용히.** 5분 넘게 키보드와 마우스 입력이 없으면 알림을 건너뜁니다. 회의에 다녀왔는데 알림창이 쌓여 있는 일이 없습니다.
- **잠시 끄기는 저절로 풀립니다.** 발표나 화면 공유처럼 꼭 꺼야 할 때는 `meonsan-pause 60`으로 60분만 끕니다. 다시 켜는 걸 잊어도 됩니다.
- **권한 요청 없음.** 알림 권한, 손쉬운 사용 권한, 앱 번들 모두 필요 없습니다.
- **설치와 제거가 각각 명령어 한 줄.** 컴파일러도, Homebrew도, 관리자 비밀번호도 필요 없습니다.

## 설계: 어셈블리보다 큰 최적화는 "존재하지 않는 것"

"세상에서 리소스를 가장 적게 쓰는 프로그램"이라는 목표로 시작했습니다.
처음엔 어셈블리로 작은 데몬을 짜는 방법을 떠올리기 쉽습니다.
하지만 macOS는 정적 바이너리를 지원하지 않아서, 어떤 언어로 짜든 프로세스가 떠 있는 동안에는 `dyld`와 시스템 라이브러리가 메모리를 차지합니다.

그래서 기다리는 일은 아예 하지 않기로 했습니다.

```
launchd (macOS에 원래 떠 있음)
   │  1200초마다
   ▼
meonsan ──▶ 최근 입력이 5분 이내인가? ──아니오──▶ 종료
               │ 예
               ▼
          CFUserNotification으로 알림 요청 (20초 뒤 자동으로 닫힘) ──▶ 즉시 종료
```

알림창은 macOS의 UserNotificationCenter가 띄우고 닫습니다.
먼산 프로세스는 요청만 보내고 바로 끝나므로, 창이 떠 있는 20초 동안에도 먼산은 실행 중이 아닙니다.

## 측정

"어셈블리가 정말 의미가 있나?"를 숫자로 확인했습니다.
같은 동작을 하는 Rust(`no_std`, `opt-level="z"`, LTO) 버전(`bench/rust`)과 아무 일도 하지 않는 빈 프로그램들을 Apple Silicon Mac에서 25회 번갈아 실행했습니다.
아래 값은 중앙값입니다.

| 대상 | 최대 RSS | 메모리 footprint | 실행 명령어 수 | 파일 크기 |
|---|---|---|---|---|
| **먼산 (arm64 어셈블리)** | **5,168 KB** | **1,504 KB** | **21.6M** | **33 KB** |
| 같은 기능의 Rust `no_std` 버전 | 5,232 KB | 1,552 KB | 21.7M | 49 KB |
| 빈 `main()` + CoreFoundation + IOKit | 5,072 KB | 1,504 KB | 20.8M | |
| 빈 `main()` (libSystem만) | 1,648 KB | 1,120 KB | 11.2M | |

실행 비용의 96%는 아무 일도 하지 않는 빈 프로그램이 CoreFoundation을 불러오는 데 쓰입니다.
먼산의 코드가 실제로 쓰는 몫은 명령어 약 0.8M, 메모리 약 96KB입니다.

어셈블리는 Rust보다 모든 항목에서 앞섰고, 최대 RSS와 footprint는 25회 내내 두 버전의 측정 범위가 겹치지 않았습니다.
그래도 차이는 최대 RSS 64KB, footprint 48KB, 파일 크기 16KB 정도입니다.

결국 언어를 바꿔서 얻는 이득보다 상주 프로세스를 없애서 얻는 이득이 훨씬 큽니다.
그리고 이 모든 비용이 20분에 한 번, 보통 0.01초 동안만 발생합니다.
위 측정은 아이콘 없이 실행한 결과입니다.
설치본처럼 먼산 아이콘을 붙이면 최대 RSS만 48KB 늘고, footprint와 명령어 수는 그대로였습니다(5회 측정).

직접 재 보려면 `make bench`(5회) 또는 `bench/run.sh 25`를 실행하세요. Rust 툴체인(`cargo`)이 있으면 Rust 버전도 함께 잽니다.
매 회차마다 진짜 알림창이 하나씩 뜹니다.

## 설치

Apple Silicon Mac이면 다른 준비물은 없습니다.

```sh
curl -fsSL https://raw.githubusercontent.com/plzfday/meonsan/main/install.sh | sh
```

| 하고 싶은 것 | 명령어 |
|---|---|
| 30분 간격으로 설치 | `curl -fsSL .../install.sh \| MEONSAN_INTERVAL=1800 sh` |
| 알림 언어 고르기 (`ko` 또는 `en`) | `curl -fsSL .../install.sh \| MEONSAN_LANG=ko sh` |
| 지금 바로 알림 띄워 보기 | `launchctl kickstart gui/$(id -u)/com.meonsan` |
| 60분 동안 끄기 (시간이 지나면 저절로 다시 켜짐) | `~/.local/bin/meonsan-pause 60` |
| 끈 것을 바로 다시 켜기 | `~/.local/bin/meonsan-pause off` |
| 제거 | `curl -fsSL .../install.sh \| sh -s -- --uninstall` |

설치 스크립트가 하는 일은 네 가지뿐입니다.
GitHub Releases에서 33KB 실행 파일을 `~/.local/bin/meonsan`에 받고, 셸 스크립트 `~/.local/bin/meonsan-pause`를 만들고, `~/Library/LaunchAgents/com.meonsan.plist`를 만들고, launchd에 등록합니다.
실행 파일은 GitHub Actions가 이 저장소의 소스로 직접 빌드해 올립니다(`.github/workflows/release.yml`).
`sudo`는 쓰지 않으며, 다시 실행해도 같은 상태로 덮어씁니다.

### 소스에서 빌드하기

Xcode Command Line Tools(`clang`)가 있다면 직접 빌드할 수도 있습니다.

```sh
git clone https://github.com/plzfday/meonsan && cd meonsan
make install      # 제거는 make uninstall
```

## 바꿔 쓰기

| 바꿀 것 | 위치 |
|---|---|
| 알림 간격 (기본 1200초) | 설치할 때 `MEONSAN_INTERVAL` 환경 변수 |
| 자리 비움 기준 (기본 5분) | `asm/meonsan.s`의 `movz/movk x9` (나노초) |
| 창이 떠 있는 시간 (기본 20초) | `asm/meonsan.s`의 `fmov d0, #20.0` |
| 알림 언어 | 설치할 때 `MEONSAN_LANG=ko` 또는 `en` (기본값: 시스템 언어) |
| 문구 | `~/Library/LaunchAgents/com.meonsan.plist`의 마지막 `<string>` 두 개. 고친 뒤 `launchctl bootout gui/$(id -u)/com.meonsan` 다음 `launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.meonsan.plist`로 다시 불러오기 |
| 아이콘 | `assets/make-icon.swift`를 고친 뒤 `make icon`, 또는 `assets/icon.png`를 원하는 PNG로 교체 |

소스를 수정했다면 `make install`을 다시 실행하면 됩니다.

## 한계

- **Apple Silicon 전용입니다.** Intel Mac에서는 실행되지 않습니다.
- **"연속으로 20분 사용"이 아니라 "20분 간격"입니다.** 정확하게 세려면 상주 프로세스가 필요해서, 리소스 0이라는 목표와 맞바꾸지 않았습니다.
- **알림창이 키보드 포커스를 가져갑니다.** 알림창이 떠 있는 동안 친 글자는 원래 앱에 들어가지 않습니다. Enter로 닫히지는 않으며, 창이 닫히면 포커스가 원래 앱으로 돌아옵니다. 테스트 방법은 [docs/manual-test.md](docs/manual-test.md)에 있습니다.
- **방해 금지 모드에서도 알림이 뜹니다.** 집중할 때일수록 눈을 쉬어야 한다고 봐서 일부러 그렇게 뒀습니다. 집중 모드 상태를 읽으려면 권한이 필요하기도 합니다. 꼭 꺼야 할 때는 `meonsan-pause`를 쓰세요.
- **화면 녹화에 알림창이 찍힙니다.** 화면 전체를 공유할 때도 같을 것으로 봅니다(직접 확인하지는 않았습니다). 발표나 화면 공유 전에는 `meonsan-pause`를 쓰세요.
- **잠자기에서 깨어날 때** launchd가 밀린 실행을 바로 처리해서 알림이 일찍 뜰 수 있습니다. 자리 비움 검사가 대부분 걸러 줍니다.

[^1]: Talens-Estarelles C. 외, "The effects of breaks on digital eye strain, dry eye and binocular vision: Testing the 20-20-20 rule", *Contact Lens and Anterior Eye* 46(2), 2023. [PubMed 35963776](https://pubmed.ncbi.nlm.nih.gov/35963776/). 대조군이 없는 소규모 연구이고, 눈물막과 안구 표면 수치는 변하지 않았습니다.

## 라이선스

MIT. [LICENSE](LICENSE)를 참고하세요.
