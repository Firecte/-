# 불씨의 숲 2.0 · Ember Grove (Godot 4 리메이크)

등불 속 마지막 불씨를 지키는 생존 게임입니다. 불씨는 빛이자 온기이고 모든 불의 씨앗입니다.
연료를 모아 불씨를 살려 두세요. 꺼진 뒤 45초 안에 되살리지 못하면 죽습니다.

[설계 문서](../docs/2.0-DESIGN.ko.md) · 1.x 소스와 안내는 저장소 루트의 [README](../README.md)

## 실행하기

1. [Godot 4.8](https://godotengine.org/download) 표준판(.NET 아님)을 받습니다.
2. Godot에서 **가져오기**로 이 폴더의 `project.godot`를 엽니다. 처음 열 때 글꼴과 아이콘을 가져오느라 잠시 걸립니다.
3. F5로 실행합니다. 타이틀에서 **새로 시작**.

Vulkan 1.0 이상(또는 Windows의 Direct3D 12)을 지원하는 그래픽 카드가 필요합니다(Forward+ 렌더러).

## 조작

| 키 | 동작 |
|---|---|
| WASD · Shift · Space | 이동 · 달리기(불씨 소모 ×1.4) · 점프 |
| 마우스 | 둘러보기 |
| 좌클릭 | 나무에서 가지 꺾기, 짐승 사냥, 불티나비 잡기, 모닥불에 가지 넣기 |
| Q | 불씨에 연료 넣기 (남은 자리에 맞는 연료를 자동 선택) |
| E | 미니게임 시작(물·소나무·모닥불·흙더미), 제단, 봉화대 |
| F | 불씨 15와 가지 3개로 모닥불 피우기 |
| R | 먹기 (모닥불 곁이면 날것을 구워 먹음) |
| Tab · Esc | 가방 · 일시정지와 설정 |

## 미니게임

| 이름 | 어디서 | 얻는 것 |
|---|---|---|
| 호수 낚시 | 물을 보고 E | 생선, 물고기 기름, 드물게 불씨석 |
| 송진 받기 | 송진 옹이가 맺힌 소나무에 E | 송진, 모두 완벽이면 불씨석 |
| 숯가마 | 모닥불에 E (가지 3개) | 숯 |
| 솔방울 받기 | 소나무에 E (하루 한 번) | 솔방울, 황금 솔방울은 불씨석 |
| 불씨석 발굴 | 빛나는 균열 흙더미에 E | 불씨석, 숯 |
| 불티나비 잡기 | 해 질 녘~밤, 빛나는 꽃 근처에서 좌클릭 | 불티, 금빛 나비는 불씨석 |

불씨석은 출발지 근처의 **불지기 제단**에서 등불 심지, 두꺼운 유리, 털 망토, 낚싯대, 잠자리채, 풀무 강화에 씁니다.

## 검사

```sh
# 자동 검사 146개 (규칙 + 실제 장면 연기 시험). 규칙만: 끝에 -- core
godot --headless --path v2 --script res://tests/run_tests.gd

# 장면 캡처 19장 (실제 렌더링). 이름을 주면 그 장면만: title day forest pond night weak beacon altar ...
godot --path v2 --fixed-fps 60 --resolution 1280x720 --script res://tests/capture.gd -- /tmp/shots

# 20초 소개 영상 (PNG 연속 이미지 + WAV, ffmpeg로 mp4)
godot --path v2 --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/demo/frame.png --script res://tests/demo_video.gd
ffmpeg -framerate 30 -i /tmp/demo/frame%08d.png -i /tmp/demo/frame.wav -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a aac -shortest demo.mp4
```

화면이 없는 리눅스에서는 `xvfb-run -a` 와 Mesa(lavapipe) Vulkan으로 캡처할 수 있습니다. 소프트웨어 렌더링은 느리므로 `--fixed-fps`로 한 프레임의 시간을 고정합니다.

## Windows 실행 파일 만들기

```sh
godot --headless --path v2 --export-release "Windows Desktop" ../build/EmberGrove2.exe
```

Godot 4.8 내보내기 템플릿이 설치되어 있어야 합니다. 프리셋은 `export_presets.cfg`에 있고 pck를 실행 파일에 넣어 파일 하나로 만듭니다. 서명하지 않은 개발판이라 Windows가 경고할 수 있습니다.

## 폴더

```
scripts/core/       규칙 (불씨, 모닥불, 아이템, 제단, 저장, 설정) - 노드 없이 검사
scripts/minigames/  미니게임마다 *_model.gd(규칙)와 *_panel.gd(화면)
scripts/actors/     플레이어, 모닥불, 봉화대, 제단, 짐승, 서리귀, 불티나비, 발굴 흙더미
scripts/world/      월드 진행, 지형, 숲, 입자 효과
scripts/audio/      합성 소리와 음악
scripts/ui/         HUD, 메뉴, 그리기 도구
shaders/            하늘, 잎, 풀, 불꽃, 연기, 서리귀, 물, 룬 돌, 화면 가장자리
tests/              자동 검사, 장면 캡처, 소개 영상
fonts/              고운바탕 Bold, 고운돋움 (SIL Open Font License, 한글 KS X 1001 범위로 줄임)
```

저장 파일: `user://ember_grove_2.json` (Windows는 `%APPDATA%\Godot\app_userdata\불씨의 숲 2.0 (Ember Grove)\`). 개인 세이브는 커밋하지 않습니다.
