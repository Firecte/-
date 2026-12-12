# 불씨의 숲 · Ember Grove Multiplayer

**1.5 개발판** · Windows x64 · C# / WinForms · 싱글플레이 및 LAN 멀티플레이

낮에는 나무와 돌을 모아 작업대를 만들고 밤에는 모닥불 곁에서 체온을 지킵니다. 토끼와 여우를 사냥해 식량과 방한 안감을 마련할 수 있습니다. 행운의 쉼터에서는 게임 재화 PIM을 사용합니다.

[개발 이력](CHANGELOG.md) · [팀 개발 절차](CONTRIBUTING.md) · [조작법과 저장 위치](docs/PLAY.ko.txt) · [검증 결과](docs/QA.ko.txt) · [1.4 구조 분석과 보안 과제](docs/REVIEW.ko.md)

## Windows에서 바로 플레이하기

Windows 10·11 x64에서 아래 두 파일 중 하나를 받으세요. .NET Framework 4.8을 권장합니다.

| 다운로드 | 실행 방법 |
| --- | --- |
| [무설치 EXE](https://github.com/Firecte/-/releases/download/v1.5.0-preview.1/EmberGroveMP.exe) | 파일을 더블클릭하고 입장 창에서 **싱글 플레이**를 선택합니다. |
| [설치용 MSI](https://github.com/Firecte/-/releases/download/v1.5.0-preview.1/EmberGroveMP-Setup.msi) | 설치 후 시작 메뉴에서 **Ember Grove Multiplayer**를 엽니다. |

두 파일은 같은 게임과 음원을 포함합니다. 무설치판과 설치판은 저장 폴더를 공유하므로 동시에 실행하지 마세요. 서명되지 않은 개발판으로 Windows에서 게시자 확인 안내가 나타날 수 있습니다. [릴리스 페이지](https://github.com/Firecte/-/releases/tag/v1.5.0-preview.1)에 파일별 SHA-256을 함께 제공합니다.

## 1.5에서 달라진 점

- 가까이 보이는 동물 위에 체력 게이지가 뜹니다. 좌클릭으로 토끼는 두 번, 여우는 세 번 맞혀야 합니다. 마지막 일격을 가한 사람만 전리품을 받습니다. 블록은 여전히 왼쪽 버튼을 길게 눌러 채집합니다.
- **생명이 0이 되면 PIM과 모든 소지품을 잃습니다.** 착용한 방한 안감과 도구도 사라지며 월드에 설치한 블록은 남습니다. 사망 상태에서 Enter를 누르면 빈 가방으로 출발지에서 부활합니다.
- 숲에 청록색 안개, 멀리 솟은 나무, 잔디 사이의 푸른 불빛과 반딧불을 더했습니다. F10에서 3D 해상도를 자동으로 조절하거나 최대 1280×720으로 고정할 수 있습니다. M을 누르면 481×481칸의 지형과 동료, 전망탑, 모닥불 위치가 보입니다.
- 1.2~1.4 개인 기록을 읽습니다. 원본이 없거나 손상되면 정상적인 `.bak`을 확인합니다. **업데이트 전에는 게임과 서버를 닫고 [저장 폴더](docs/PLAY.ko.txt)를 별도로 백업하세요.**

## 처음 빌드하기

Windows 10 또는 11 x64에서 Git, 64비트 PowerShell 7, .NET Framework 4.8을 준비합니다. Windows에 포함된 .NET Framework C# 컴파일러를 사용합니다. 빌드 중 별도로 내려받는 라이브러리는 없습니다.

```powershell
git clone https://github.com/Firecte/-.git EmberGrove
Set-Location EmberGrove
pwsh -NoProfile -File ./dev.ps1
./work/EmberGroveMP.exe
```

입장 창에서 **싱글 플레이**를 누르면 바로 시작합니다. 빌드할 때 생성한 음원이 EXE에 포함됩니다. 게임만 체험할 사람에게는 이 EXE 한 개를 전달할 수 있습니다.

## 테스트와 설치 파일

저장소 최상위에서 실행합니다. 빌드 전 실행 중인 게임과 서버 창을 닫아 주세요.

| 명령 | 결과 |
| --- | --- |
| `pwsh -NoProfile -File ./dev.ps1` | 게임과 테스트 실행 파일을 `work/`에 생성 |
| `pwsh -NoProfile -File ./dev.ps1 -Test` | 빌드 후 게임 기능, 화면 갱신, 로컬 서버 3개 순으로 검사 |
| `pwsh -NoProfile -File ./dev.ps1 -Test -Package` | 검사까지 통과하면 `outputs/EmberGroveMP-Setup.msi` 생성 |

설치 파일을 만들 때는 Windows Installer와 `makecab.exe`가 필요합니다. 현재 배포본은 서명되지 않은 개발판입니다. 빌드 결과물과 개인 저장 데이터는 Git에서 제외합니다.

## 친구와 접속하기

1. **호스트와 참가자 모두 1.5**로 실행합니다. 1.4와는 통신 규격이 다릅니다. 한 명이 **서버 3개 열기**에서 사설 IPv4 주소를 선택해 서버를 시작합니다.
2. 호스트를 포함해 각자 다른 아이디를 입력하고 같은 호스트 주소와 서버 번호를 선택합니다.
3. 01 솔바람 숲, 02 서리 호수, 03 노을 능선은 각각 별도 월드입니다. 서버 창을 닫으면 세 월드의 접속이 종료됩니다.

게임은 TCP 31431–31433을 사용합니다. 아이디는 호스트 단위로 등록되며 첫 등록 시 발급된 키가 Windows 사용자 계정에 연결됩니다. 통신 암호화와 계정 복구 기능이 없어 **신뢰하는 사설 네트워크에서만** 사용하세요.

## 다음 작업

[팀 개발 절차](CONTRIBUTING.md)에서 수정할 파일과 테스트 방법을 찾을 수 있습니다. [구조 분석과 보안 과제](docs/REVIEW.ko.md)에 호스트의 진행도 검증, 연결이 끊겼을 때의 보상 복구, 호스트 월드 백업과 여러 PC를 이용한 검증 계획을 정리했습니다.
