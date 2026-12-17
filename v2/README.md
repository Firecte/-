# 불씨의 숲 2.11 · Ember Grove (Godot 4)

허리에 찬 등불 속 마지막 불씨를 지키는 생존 게임입니다. 불씨는 빛이자 온기이고 모든 불의 씨앗입니다.
맨손으로 시작해 가지를 줍고 도구를 만들고, 나무를 베고 사냥하며 불씨를 살려 두세요.
꺼진 뒤 45초 안에 되살리지 못하면 죽습니다. 언덕·사막·섬의 봉화대 세 곳에 불을 옮기면 숲에 불이 돌아옵니다.

[2.11에서 바뀐 점](#211에서-바뀐-점) · [2.1 변경 설계](../docs/2.1-DESIGN.ko.md) · [2.0 설계](../docs/2.0-DESIGN.ko.md) · 1.x 소스와 안내는 저장소 루트의 [README](../README.md)

## 2.11에서 바뀐 점

- 토끼와 사슴은 다가가도 달아나지 않고 풀을 뜯으며 돌아다닙니다. 총소리나 횃불에도 놀라 달아나지 않습니다.
- 한 대 맞으면 5~7초 동안 겁에 질려 이리저리 달아납니다. 곧장 멀어지지 않고 짧게 달리다 크게 꺾고, 가끔 멈칫하며 방향을 종잡을 수 없습니다. 그 뒤에는 다시 차분해집니다.
- 토끼 체력 1 → 2: 맨손 한 대에는 버티고 달아나며, 도끼·창이면 한 번에 잡힙니다.
- 멧돼지(낮에 가까이 가면 들이받음)와 새 떼(가까이 가면 날아오름)는 2.1과 같습니다. 저장은 2.1과 같은 파일을 이어 씁니다.

## 실행하기

1. [Godot 4.8](https://godotengine.org/download) 표준판(.NET 아님)을 받습니다.
2. Godot에서 **가져오기**로 이 폴더의 `project.godot`를 엽니다. 처음 열 때 글꼴·소리를 가져오느라 잠시 걸립니다.
3. F5로 실행합니다. 타이틀에서 **새 숲에서 시작**.

Vulkan 1.0 이상(또는 Windows의 Direct3D 12)을 지원하는 그래픽 카드가 필요합니다(Forward+ 렌더러).
새 숲은 시작할 때마다 지형이 달라지며, 1km 땅을 만드는 데 몇 초 걸립니다.

## 조작 (설정 → 조작에서 바꿀 수 있음)

| 키 | 동작 |
|---|---|
| WASD · Shift · Space | 이동 · 달리기(불씨 소모 ×1.4) · 점프 |
| 마우스 | 둘러보기 |
| 좌클릭 | 쓰기·때리기: 가지 꺾기, 나무 베기, 바위 캐기, 사냥, 총 쏘기, 모닥불에 넣기 |
| 우클릭 | 겨누기(총) · 눌렀다 떼면 창 던지기 |
| E | 줍기 · 살피기 · 미니게임 · 탈것 고치기와 타기/내리기 |
| Q | 등불에 연료 넣기 (남은 자리에 맞는 연료를 자동 선택) |
| F | 불씨 15와 가지 3개로 모닥불 피우기 |
| R | 먹기 (모닥불 곁이면 날것을 구워 먹음) |
| C · Tab · M | 제작 · 가방 · 지도 |
| 1~6 · 휠 | 맨손 · 도끼 · 곡괭이 · 창 · 횃불 · 화승총 |
| Ctrl | 비행기 기수 내리기 (Space는 올리기) |
| F11 · Esc | 전체 화면 · 일시정지와 설정 |

게임패드도 함께 쓸 수 있습니다(왼쪽 스틱 이동·누르면 달리기, 오른쪽 스틱 시점·누르면 비행기 기수 내리기, RT 쓰기, LT 겨누기, A 점프, X 줍기, Y 연료, B 먹기, 십자 위 모닥불·아래 제작·오른쪽 지도, Back 가방, LB/RB 도구, Start 일시정지).
맨손 칸을 든 채로 나무·바위·짐승을 치면 가진 도구 중 맞는 것을 자동으로 꺼내 씁니다.

## 처음 하루

1. 바닥의 마른 가지를 바라보고 E로 줍고, Q로 등불에 넣습니다.
2. 돌멩이와 억센 풀(풀줄기)을 모아 C 제작 창에서 **돌도끼**를 만듭니다.
3. 나무를 도끼로 여러 번 치면 홈이 깊어지다 쓰러집니다. 수관 옆에 떨어진 가지·열매·솔방울을 줍고, 줄기는 잘라 통나무로 줍습니다.
4. 밤(8분)에는 서리귀와 재귀가 옵니다. 모닥불 곁에 머물고, 횃불·창·총으로 쫓으세요.
5. 야영지 **작업대**에서 화승총·화약·탄환을 만들고, 고장 난 탈것을 고쳐 봉화대로 갑니다.

## 미니게임

| 이름 | 어디서 | 필요한 도구 | 얻는 것 |
|---|---|---|---|
| 호수 낚시 | 물을 보고 E | 낚싯대 | 생선, 물고기 기름, 드물게 불씨석 |
| 송진 받기 | 송진 옹이가 맺힌 소나무에 E | 돌칼 | 송진, 모두 완벽이면 불씨석 |
| 숯가마 | 모닥불에 E (가지 3개) | - | 숯 |
| 솔방울 받기 | 소나무에 E (하루 한 번) | 바구니 | 솔방울, 황금 솔방울은 불씨석 |
| 불씨석 발굴 | 빛나는 균열 흙더미에 E | 나무 삽 | 불씨석, 숯 |
| 불티나비 잡기 | 해 질 녘~밤, 빛나는 꽃 근처에서 좌클릭 | 잠자리채 | 불티, 금빛 나비는 불씨석 |

불씨석은 출발지 근처의 **불지기 제단**에서 등불 심지, 두꺼운 등불 유리, 털 망토, 튼튼한 낚싯대, 고운 잠자리채, 가죽 풀무 강화와 짐승 기름·구운 고기 교환에 씁니다.

## 함께하기 (LAN)

- 여는 사람: 타이틀 **함께하기 (LAN) → 내 숲 열기**, 또는 게임 중 Esc → **LAN에 열기**. 화면에 내 PC 주소가 나옵니다.
- 들어가는 사람: 같은 공유기(같은 네트워크)에서 타이틀 **함께하기 (LAN)** → 여는 사람의 주소 입력 → **이 주소로 들어가기**.
- UDP 31431 포트를 씁니다. Windows 방화벽이 허용을 물으면 '개인 네트워크'를 허용하세요. 최대 8명.
- 숲(나무·가지·떨어진 물건·모닥불·봉화대·탈것·시간)은 함께 나누고, 불씨·생명·가방은 각자 가집니다. 들어온 사람의 진행은 저장되지 않습니다.

## 검사

```sh
# 스크립트 문법 검사 (모든 .gd를 불러 봄)
godot --headless --path v2 --script res://tests/check_scripts.gd

# 자동 검사 (규칙 + 실제 장면 연기 시험 + 버그 재현 검사). 규칙만: 끝에 -- core
godot --headless --path v2 --script res://tests/run_tests.gd

# LAN 검사: 한 PC에서 호스트와 참가자 두 프로세스를 띄워 연결·숲 공유 확인
GODOT=godot v2/tests/lan_test.sh

# 장면 캡처 (실제 렌더링). 이름을 주면 그 장면만:
# title camp lantern chop forest lake desert hills car boat plane animals birds night rain sand
# fishing rhythm kiln catch dig gun craft bag map settings death ending
godot --path v2 --fixed-fps 60 --resolution 1280x720 --script res://tests/capture.gd -- /tmp/shots

# 손·도구 자세만 빠르게 확인
godot --path v2 --fixed-fps 60 --resolution 960x540 --script res://tests/pose_lab.gd -- /tmp/poses

# 20초 소개 영상 (나무 베기 → 줍기 → 짐승 → 총 → 자동차·배·비행기 → 밤 → 끝 화면)
# 프레임 PNG와 frame.wav를 쓰고, 로그의 "영상 시작 프레임"부터 ffmpeg로 묶는다
godot --path v2 --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/demo/frame.png --script res://tests/demo_video.gd

# 30초 출시 영상 (꺼진 불씨 → 제목 → 맨손 제작 → 나무 베기 → 짐승 → 화승총 → 미니게임 넷
#   → 자동차·배·수상비행기 → 밤의 서리귀 → 봉화대 → 끝 화면). 100bpm 박자에 맞춰 장면이 바뀐다.
# render: tests/trailer_video.gd를 1920×1080으로 찍는다(무비 메이커는 --resolution을 따르지 않아
#         찍는 동안만 v2/override.cfg에 창 크기를 적었다가 지운다). xvfb-run 필요.
# build:  쓸 구간만 이어 붙이고, 같은 박으로 새로 합성한 음악을 게임 소리 밑에 깔아 mp4로 만든다.
python3 v2/tools/make_trailer.py render /tmp/trailer godot
python3 v2/tools/make_trailer.py build /tmp/trailer EmberGrove_trailer_30s.mp4
```

화면이 없는 리눅스에서는 `xvfb-run -a` 와 Mesa(lavapipe) Vulkan으로 캡처할 수 있습니다. 소프트웨어 렌더링은 느리므로 `--fixed-fps`로 한 프레임의 시간을 고정합니다.
검사와 캡처는 저장·기록·설정 경로를 검사용 파일로 바꿔 쓰므로 내 저장을 건드리지 않습니다.

## 소리 다시 만들기

```sh
python3 v2/tools/make_audio.py   # numpy 필요. audio/sfx(효과음·반복음)와 audio/music(6곡)을 새로 씀
```

모든 효과음과 음악은 이 스크립트가 합성합니다(외부 음원 없음). 어떤 소리를 어디에 쓰는지는 `scripts/audio/sound_manifest.gd`에 있습니다.

## Windows 실행 파일 만들기

```sh
godot --headless --path v2 --export-release "Windows Desktop" ../build/EmberGrove2_11.exe
```

Godot 4.8 내보내기 템플릿이 설치되어 있어야 합니다. 프리셋은 `export_presets.cfg`에 있고 pck를 실행 파일에 넣어 파일 하나로 만듭니다(`tests/`, `tools/`, 문서는 빠짐).
서명하지 않은 미리보기판이라 Windows가 "알 수 없는 게시자" 경고를 띄울 수 있습니다(추가 정보 → 실행).

## 폴더

```
scripts/core/       규칙 (불씨, 모닥불, 아이템, 제작, 제단, 조작 키, 안내, 기록, 저장, 설정) - 노드 없이 검사
scripts/minigames/  미니게임마다 *_model.gd(규칙)와 *_panel.gd(화면)
scripts/actors/     플레이어, 양손, 모닥불, 봉화대, 제단, 작업대, 짐승, 새 떼, 서리귀·재귀, 탈것, 줍는 물건, 던진 창
scripts/world/      월드 진행, 지형(높이·조각·물), 숲과 쓰러지는 나무, 흩어진 채집물, 명소 배치, 날씨, 상호작용, 입자 효과
scripts/net/        LAN 협동 (ENet) 과 동료 모습
scripts/audio/      소리 목록과 재생
scripts/ui/         HUD, 메뉴, 불러오기 화면, 그리기 도구
shaders/            지형, 하늘, 잎, 나무껍질, 벤 단면, 풀, 불꽃, 연기, 서리귀, 물, 룬 돌, 화면 가장자리
audio/              합성한 효과음(sfx)과 음악(music)
tools/              소리 합성 스크립트
tests/              문법 검사, 자동 검사, LAN 검사, 장면 캡처, 손 자세
fonts/              고운바탕 Bold, 고운돋움 (SIL Open Font License, 한글 KS X 1001 범위로 줄임)
```

저장 파일: `user://ember_grove_2_1.json`(2.1과 같은 파일), 기록 `user://records.json`, 설정 `user://settings.cfg`
(Windows는 `%APPDATA%\EmberGrove2\`). 개인 세이브는 커밋하지 않습니다.
