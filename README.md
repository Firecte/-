# 불씨의 숲 · Ember Grove Multiplayer

**1.6.1 개선판** · Windows x64 · C# / WinForms · 싱글플레이와 LAN 서버 3개

[조작법과 저장 위치](docs/PLAY.ko.txt) · [버전별 변경](CHANGELOG.md) · [검증 결과와 남은 과제](docs/QA.ko.txt) · [팀 개발 절차](CONTRIBUTING.md)

> **2.12 미리보기 (Godot 4 리메이크)** · `feature/2.12-godot` 브랜치의 [실행·조작 안내](v2/README.md)를 참고하세요.
> 물오리가 같은 호수의 다른 지점으로 날아가 수면에 내려앉습니다. 사막에서는 선인장 가시를 조심하고, 모래폭풍이 오기 전에 청록색 깃발이 달린 대피소로 피하세요.
> 블록 채굴 대신 허리 등불 속 **불씨를 지키는 생존**입니다. 맨손으로 시작해 도구를 만들고, 나무를 베어 쓰러뜨리고,
> 짐승과 새를 사냥하고, 자동차·배·수상비행기를 고쳐 1km 숲·호수·사막의 봉화대 세 곳에 불을 옮깁니다. LAN 협동 지원.
> [2.1 변경 설계](docs/2.1-DESIGN.ko.md) · [2.0 설계](docs/2.0-DESIGN.ko.md) · 아래 내용은 1.6.1(C# WinForms) 기준입니다.

## 바로 체험하기

1. 기존 사용자는 먼저 게임과 호스트를 닫고 `%LOCALAPPDATA%\EmberGrove` 및 `%LOCALAPPDATA%\EmberGroveMP`를 따로 백업합니다. 1.6.1 기록은 이전 버전에서 읽을 수 없습니다.
2. 배포본의 `EmberGroveMP.exe`를 실행하거나 `EmberGroveMP-Setup.msi`로 설치합니다. 입장 창에서 **싱글 플레이**를 선택합니다. 1.6.1은 서명되지 않은 개발판입니다.
3. F4로 음악을 고르고, V로 탐험차를 타고 출발지 근처 호수를 찾아보세요. 나룻배로 자동 전환됩니다. 하차 후 동물을 조준해 좌클릭으로 사냥하거나 하늘을 나는 파랑새를 관찰할 수 있습니다.
4. 정차한 동료의 차나 배 옆에서 X를 누르면 동승합니다. 혼자 비행하려면 평지에서 B로 이륙하세요. Space로 상승하고 Ctrl로 하강합니다. B로 자동 착륙합니다.
5. 낮은 12분, 밤은 8분입니다. 해가 지기 전에 불을 피우고 F4로 **04 불씨의 노래**를 골라 보세요.

## 소스에서 빌드하기

팀의 [1.5 개발판 1](https://github.com/Firecte/-/tree/648b86cf70305e3cd77e3ef029b1bbd75b030ca7)과 [1.6 원본](https://github.com/Firecte/-/commit/e098af2dc2d44239d1627733c8e4be2f48058493)을 잇는 브랜치는 `feature/1.6.1-ember-skies`입니다. 팀원이나 Codex에 이 브랜치 주소를 전달하세요. 소스 ZIP을 풀었다면 해당 폴더에서 빌드 명령부터 실행합니다.

Windows 10·11 x64, 64비트 PowerShell 7, .NET Framework 4.8, Node.js 18 이상을 준비합니다. Node.js는 음원 생성용이며 게임 실행에는 필요하지 않습니다. 별도 npm 패키지 없이 빌드합니다.

```powershell
git clone --branch feature/1.6.1-ember-skies https://github.com/Firecte/-.git EmberGrove
Set-Location EmberGrove
pwsh -NoProfile -File ./dev.ps1 -Test -Package
./work/EmberGroveMP.exe
```

네 곡의 WAV 원본과 60초 비교 음원은 `node ./music/Score.cjs ./outputs/Music`으로 다시 만들 수 있습니다.

## 테스트와 설치 파일

저장소 최상위에서 실행합니다. 빌드 전 실행 중인 게임과 서버 창을 닫아 주세요.

| 명령 | 결과 |
| --- | --- |
| `pwsh -NoProfile -File ./dev.ps1` | 게임과 테스트 실행 파일을 `work/`에 생성 |
| `pwsh -NoProfile -File ./dev.ps1 -Test` | 빌드 후 게임 기능, 화면 갱신, 로컬 서버 3개 순으로 검사 |
| `pwsh -NoProfile -File ./dev.ps1 -Test -Package` | 검사까지 통과하면 `outputs/EmberGroveMP-Setup.msi` 생성 |

설치 파일을 만들 때는 Windows Installer와 `makecab.exe`가 필요합니다. 현재 배포본은 서명되지 않은 개발판입니다. 빌드 결과물과 개인 저장 데이터는 Git에서 제외합니다.

## 친구와 접속하기

1. **호스트와 참가자 모두 1.6.1**로 실행합니다. 1.6.0과는 통신 규격이 다릅니다. 한 명이 **서버 3개 열기**에서 사설 IPv4 주소를 선택해 서버를 시작합니다.
2. 호스트를 포함해 각자 다른 아이디를 입력하고 같은 호스트 주소와 서버 번호를 선택합니다.
3. 01 솔바람 숲, 02 서리 호수, 03 노을 능선은 각각 별도 월드입니다. 서버 창을 닫으면 세 월드의 접속이 종료됩니다.

게임은 TCP 31431–31433을 사용합니다. 아이디는 호스트 단위로 등록되며 첫 등록 시 발급된 키가 Windows 사용자 계정에 연결됩니다. 통신 암호화와 계정 복구 기능이 없어 **신뢰하는 사설 네트워크에서만** 사용하세요.

## 다음 작업

[팀 개발 절차](CONTRIBUTING.md)에서 수정할 파일과 테스트 방법을 찾을 수 있습니다. [구조 분석과 보안 과제](docs/REVIEW.ko.md)에 호스트의 진행도 검증, 연결이 끊겼을 때의 보상 복구, 호스트 월드 백업과 여러 PC를 이용한 검증 계획을 정리했습니다.
