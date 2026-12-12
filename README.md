# 불씨의 숲 · Ember Grove Multiplayer

**1.4 개발판** · Windows x64 · C# / WinForms · 싱글플레이 및 LAN 멀티플레이

낮에는 나무와 돌을 모아 작업대를 만들고 밤에는 모닥불 곁에서 체온을 지킵니다. 토끼와 여우를 사냥해 식량과 방한 안감을 마련할 수 있습니다. 행운의 쉼터에서는 게임 재화 PIM을 사용합니다.

[개발 이력](CHANGELOG.md) · [팀 개발 절차](CONTRIBUTING.md) · [조작법과 저장 위치](docs/PLAY.ko.txt) · [검증 결과와 개선 후보](docs/QA.ko.txt)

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

1. 참가자 모두 같은 버전으로 실행합니다. 한 명이 **서버 3개 열기**에서 사설 IPv4 주소를 선택해 서버를 시작합니다.
2. 호스트를 포함해 각자 다른 아이디를 입력하고 같은 호스트 주소와 서버 번호를 선택합니다.
3. 01 솔바람 숲, 02 서리 호수, 03 노을 능선은 각각 별도 월드입니다. 서버 창을 닫으면 세 월드의 접속이 종료됩니다.

게임은 TCP 31431–31433을 사용합니다. 아이디는 호스트 단위로 등록되며 첫 등록 시 발급된 키가 Windows 사용자 계정에 연결됩니다. 통신 암호화와 계정 복구 기능이 없어 **신뢰하는 사설 네트워크에서만** 사용하세요.

## 다음 작업

[팀 개발 절차](CONTRIBUTING.md)에서 수정할 파일과 테스트 방법을 찾을 수 있습니다. 우선 검토할 과제는 진행도와 보상 검증, 백업과 복원, 여러 PC에서의 동시 접속 검증입니다. [검증 기록](docs/QA.ko.txt)에 1.4에서 확인한 범위와 남은 한계를 정리했습니다.
