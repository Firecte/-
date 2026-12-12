# 팀에서 업데이트하는 방법

## 1.6.1 소스 받기

```powershell
git clone --branch feature/1.6.1-ember-skies https://github.com/Firecte/-.git EmberGrove
Set-Location EmberGrove
pwsh -NoProfile -File ./dev.ps1 -Test -Package
```

기존 저장소라면 변경 사항을 보존한 뒤 `git fetch origin`으로 원격 브랜치를 갱신하세요. 새 기능은 개선판 브랜치에서 분기합니다.

## 첫 변경 올리기

[시작 안내](README.md)에 따라 복제한 뒤 저장소 최상위에서 진행합니다. 아래는 사냥 동작을 고치고 회귀 테스트를 추가하는 예시입니다. 변경 파일과 브랜치 이름은 작업에 맞춰 바꿉니다.

```powershell
git switch feature/1.6.1-ember-skies
git switch -c feature/hunt-feedback
# work/Hunt.cs와 work/UpdateTests.cs를 수정한 뒤 실행
pwsh -NoProfile -File ./dev.ps1 -Test
git status --short
git add -- work/Hunt.cs work/UpdateTests.cs
git diff --cached
git commit -m "사냥 피드백 변경 및 회귀 테스트 추가"
git push -u origin feature/hunt-feedback
```

[Pull requests](https://github.com/Firecte/-/pulls)에서 대상 브랜치를 `feature/1.6.1-ember-skies`로 지정하고 변경 이유, 재현 방법, 테스트 결과를 적습니다. 저장 형식이나 멀티플레이 통신이 바뀌면 이전 버전에서의 영향도 적어 주세요.

원본 저장소에 직접 푸시하려면 쓰기 권한이 필요합니다. 권한이 없는 경우 GitHub에서 포크하고 본인 포크를 복제한 뒤 그곳에 브랜치를 올려 원본 `Firecte/-`의 `feature/1.6.1-ember-skies`로 풀 리퀘스트를 보냅니다.

## 어디를 수정할까

게임 실행 파일과 테스트는 같은 C# 소스를 공유합니다. `Grove`는 여러 파일로 나뉜 partial 클래스입니다. 아래 파일은 모두 [work](work/)에 있습니다.

| 작업 | 관련 파일 |
| --- | --- |
| 차·배와 전환 | [Travel.cs](work/Travel.cs) |
| 새, 사냥 반응, 이동·사냥 검사 | [Birds.cs](work/Birds.cs), [Impacts.cs](work/Impacts.cs), [TravelTests.cs](work/TravelTests.cs) |
| 동승, 비행과 시간 | [Passengers.cs](work/Passengers.cs), [Flight.cs](work/Flight.cs), [SunCycle.cs](work/SunCycle.cs) |
| 비행·동승 및 도주 검사 | [EnhancedTests.cs](work/EnhancedTests.cs), [EscapeTests.cs](work/EscapeTests.cs) |
| 네 곡의 작곡·렌더링, 선곡과 믹싱 | [Score.cjs](music/Score.cjs), [Score.cs](work/Score.cs) |
| 게임 루프, 입력, 렌더링, 프레임과 해상도 | [Grove.cs](work/Grove.cs), [Smooth.cs](work/Smooth.cs) |
| 안개, 조명, 숲 배경, 주변 지도 | [Forest.cs](work/Forest.cs), [Map.cs](work/Map.cs) |
| 체력, 사망, 부활, 개인 기록과 복구 | [Survival.cs](work/Survival.cs), [Progress.cs](work/Progress.cs) |
| 지형과 이동 경로 | [TerrainGen.cs](work/TerrainGen.cs), [Routes.cs](work/Routes.cs) |
| 동물, 서리귀, 사냥 판정 | [Wildlife.cs](work/Wildlife.cs), [Hunt.cs](work/Hunt.cs) |
| 전리품과 요리, 제작, 설정 | [Loot.cs](work/Loot.cs), [Inventory.cs](work/Inventory.cs), [Choices.cs](work/Choices.cs) |
| 캐릭터 모델과 동작 | [Models.cs](work/Models.cs), [Motion.cs](work/Motion.cs), [Partner.cs](work/Partner.cs) |
| 효과음 생성, 재생, 음악 | [Foley.cs](work/Foley.cs), [Stage.cs](work/Stage.cs), [Ambience.cs](work/Ambience.cs) |
| 호스트와 클라이언트, 입장 창, 동기화 | [Network.cs](work/Network.cs), [GameNet.cs](work/GameNet.cs) |

새 게임 소스를 만들면 [build.ps1](work/build.ps1)의 게임과 테스트 컴파일 명령 양쪽에 추가합니다. 테스트 전용 소스는 `/define:TEST`가 있는 명령에만 추가합니다. UTF-8로 저장하고 .NET Framework 기본 컴파일러가 이해하는 C# 문법을 사용합니다.

## 실패한 테스트 좁히기

`dev.ps1`로 한 번 빌드한 뒤 `work` 폴더에서 아래 명령 중 필요한 것을 실행합니다. Windows 데스크톱 세션에서 실행하세요.

| 명령 | 확인 범위 |
| --- | --- |
| `./Test.exe features` | 제작, 사냥과 요리, 사망·부활, 이전 기록과 백업 복구, 몬스터 이동, 카메라, 해상도와 지도 |
| `./Test.exe pace` | 화면 밖 창에서 짧은 시간 동안 프레임이 정상 갱신되는지 검사 |
| `./Test.exe` | 같은 PC에서 TCP 41331–41333을 사용해 아이디, 월드 분리, 동작·소리와 체력 동기화, 중복 사냥, 블록 승인, 보상 저장과 재접속 검사 |

[Windows 자동 검사](.github/workflows/windows.yml)는 `main`을 대상으로 하는 PR에서 위 검사를 실행하고 MSI를 관리 추출해 게임 EXE의 SHA-256을 빌드본과 대조합니다. GitHub의 임시 Windows 환경에서 MSI 신규 설치, 입장 창 실행, 제거를 확인합니다. 성공한 작업의 `EmberGrove-Windows-x64`에는 EXE와 MSI, SHA-256 목록을, `EmberGrove-screenshots`에는 싱글 테스트 화면 14장을 각각 7일 동안 보관합니다.

1.6.1 개발판의 공개 배포는 원본 저장소의 `v1.6.1-preview.1` 태그를 푸시했을 때만 진행합니다. 해당 태그의 Windows 검사를 통과한 파일만 GitHub 사전 릴리스에 게시하고, 공개 링크에서 다시 받은 파일의 SHA-256을 대조합니다. PR 검사는 읽기 권한으로 실행됩니다.

20초 시연을 재현하려면 빌드 후 work 폴더에서 아래 명령을 실행합니다. 약 2.5GB의 중간 프레임 파일과 오디오를 생성합니다. Windows Media Foundation이 필요합니다.

```powershell
./Test.exe improved
& "$env:WINDIR/Microsoft.NET/Framework64/v4.0.30319/csc.exe" /nologo /codepage:65001 /optimize+ /platform:x64 /out:Movie.exe Movie.cs
./Movie.exe
```

`Test.exe tour`, `Test.exe watch`, `Test.exe audio`는 사냥과 제작 시연, 동료 시점, 음향과 양손 채집을 확인하는 추가 검사입니다. 원본 영상과 오디오 파일이 생성되므로 여러 GB의 여유 공간을 확보하세요.

네트워크 테스트가 실패하면 다른 테스트가 같은 포트를 사용 중인지, 로컬 루프백 연결이 가능한지 확인합니다. 화면 밖 프레임 수만으로 실제 플레이 성능을 판단하기는 어렵습니다. 여러 PC에 영향을 주는 변경은 신뢰하는 LAN에서도 확인하고 결과를 기록합니다.

테스트용 키와 월드는 `work/test-<고유값>/`에 생성됩니다. 실제 세이브, 인증 키, 사용자 이름이나 IP가 보이는 화면, 빌드 결과물은 커밋에서 제외하세요. 새 저장 형식을 시험하기 전에 게임과 서버를 닫고 [저장 폴더](docs/PLAY.ko.txt)를 별도로 백업하세요.

## 새 버전 배포 전

- 게임 내 버전과 `Grove.cs`의 어셈블리 버전, [package.ps1](work/package.ps1)의 제품·파일 버전과 업그레이드 범위를 함께 확인합니다.
- `pwsh -NoProfile -File ./dev.ps1 -Test -Package`로 빌드한 뒤, 별도 Windows 환경에서 신규 설치와 업그레이드, 제거, 저장 데이터 복원까지 확인합니다.
- [개발 이력](CHANGELOG.md), [조작 안내](docs/PLAY.ko.txt), [검증 기록](docs/QA.ko.txt)에 변경점과 확인하지 못한 항목을 남깁니다.
