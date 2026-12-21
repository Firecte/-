# 불씨의 숲 개발 안내

## 프로젝트를 열었을 때

- [README.md](README.md)와 [CONTRIBUTING.md](CONTRIBUTING.md)에서 현재 빌드 방법과 소스 구성을 확인한다. 작업 전 현재 브랜치, 수정 중인 파일, 최근 커밋을 확인하고 기존 변경을 보존한다.
- [CHANGELOG.md](CHANGELOG.md)는 초기 웹 실험부터 Windows 1.4까지의 보관본과 이후 버전별 변경을 정리한 기록이다. 초기 이력은 당시 보관한 소스를 재구성한 기록이다. 새 기능은 최신 Windows 소스에서 이어간다.
- 조작과 저장 호환성은 [플레이 안내](docs/PLAY.ko.txt), 이전 검증 범위와 개선 후보는 [검증 기록](docs/QA.ko.txt)을 참고한다. 개선 후보는 검토용이며 요청한 변경에 집중한다.

## 1.6.1에서 이어갈 설계

- 팀의 1.5 개발판 1에서 1.6과 1.6.1 순으로 개발했다. `feature/1.6.1-ember-skies`가 개선판 기준이다. 동물 도주, 두 좌석의 승하차와 서버 간 분리, 1인승 비행, 낮과 밤의 시간 변환, F4 선곡을 함께 검사한다. 기존 개인 기록 101~103의 읽기와 104 저장을 유지한다.

- Windows x64용 C# WinForms 생존 게임이다. 실행 파일 하나에 빌드 중 생성한 음향이 포함되며 MSI 설치판도 제공한다. 캐릭터와 월드는 독자적으로 디자인한다.
- 싱글플레이와 호스트 한 대에서 여는 LAN 월드 3개를 지원한다. 아이디는 호스트 단위로 관리한다. PIM은 게임 속 재화다. 현재 기획 범위에서 24시간 서버, 건축물 소유권, 상점과 거래소는 제외되어 있다.
- 동물은 마우스 왼쪽 클릭으로 사냥하고 블록은 같은 버튼을 길게 눌러 채집한다. 입력 변경 시 두 동작이 충돌하지 않는지 확인한다. 걷기·달리기, 양손 채집과 소리는 본인 시점과 멀티플레이 동료 시점에서 함께 확인한다.
- 저장 형식이나 동기화 규칙을 수정할 때는 기존 기록과의 호환성, 호스트와 참가자 양쪽의 처리, 중복 보상 가능성을 확인한다. 개인 세이브와 인증 키를 커밋에 포함하지 않는다.

## 변경 검증

- 게임 코드는 `work/`에 있다. 새 C# 파일은 `work/build.ps1`에서 해당 컴파일 대상에 명시적으로 추가한다.
- Windows 데스크톱, Node.js 18 이상과 64비트 PowerShell 7에서 저장소 루트의 `pwsh -NoProfile -File ./dev.ps1 -Test`로 검증한다. 배포 관련 변경에는 `-Package`를 추가한다. 로컬 통신 검사는 루프백 TCP 41331–41333을 사용한다.
- 테스트를 실행할 수 없는 환경이면 확인한 내용과 Windows에서 남은 검사를 구분해 보고한다. 로컬 서버 검사와 서로 다른 PC 사이의 LAN 검증도 구분한다.
- 변경 사항, 실제 테스트 결과, 남은 문제와 우선 검토할 개선점을 간단히 기록한다. 배포 버전이 바뀌면 사용 안내와 개발 이력도 갱신한다.

## 2.0 리메이크 (v2/, Godot 4)

- `feature/2.0-godot` 브랜치의 `v2/`는 Godot 4.8(GDScript)로 새로 만드는 2.0이다. 1.x 소스(`work/`)는 참고용으로 그대로 둔다. 설계는 [2.0 설계 문서](docs/2.0-DESIGN.ko.md), 실행과 조작은 [v2 안내](v2/README.md)를 본다.
- 핵심 메타: 등불 속 불씨(0~100)가 계속 줄고, 꺼지면 45초 잿불 유예 뒤 죽는다. 블록 채굴·설치는 넣지 않는다(마인크래프트와의 차별화). 미니게임과 캐릭터는 독자적으로 디자인한다.
- 규칙은 `scripts/core/`와 미니게임 `*_model.gd`에 두고 노드와 분리한다. 검증은 `godot --headless --path v2 --script res://tests/run_tests.gd`(규칙만은 `-- core`). 화면 변경은 `tests/capture.gd`로 실제 렌더링을 찍어 확인한다.
- 저장 형식(`user://ember_grove_2_1.json`, 2.0은 `ember_grove_2.json`)을 바꾸면 `SaveGame.VERSION`과 `SaveGame.load_into`, `SurvivalState.load_dict`의 범위 검사를 함께 고친다.

## 2.1 (feature/2.1-godot)

- 2.1 변경 내용과 점검 목록 28개 처리 결과는 [2.1 변경 설계](docs/2.1-DESIGN.ko.md)에 있다. 맨손 시작·양손·허리 등불, 나무 베기(`felled_tree.gd`), 떨어진 물건 줍기(`pickup.gd`), 제작(`core/crafting.gd`), 탈것(`vehicle.gd`), LAN 협동(`scripts/net/`)이 새로 들어갔다.
- 사용자 데이터 폴더는 `EmberGrove2`(project.godot의 custom_user_dir)다. 검사 코드는 `SaveGame.path`·`Records.path`·`Settings.path`를 검사용 파일로 바꿔 내 저장을 건드리지 않는다. 새 검사도 같은 방식을 쓴다.
- 새 스크립트를 넣으면 `godot --headless --path v2 --import`로 클래스 목록을 새로 만들고 `tests/check_scripts.gd`로 문법을 확인한다. GDScript는 Variant에서 타입을 추론하지 못하면 문법 오류이므로 `var x: float = ...`처럼 타입을 적는다.
- LAN 동기화를 바꾸면 `tests/lan_test.sh`(같은 PC 두 프로세스, 포트 31499)를 돌린다. 숲에 영향을 주는 사건은 `world.net.event(...)`로 보내고, 호스트가 적용 후 다른 참가자에게 다시 보낸다. 짐승·새·서리귀와 불씨·가방은 각자 따로다. 서로 다른 PC 사이 연결은 아직 확인하지 않았다.
- 짐승과 새는 처음부터 맵 곳곳에 두고 자유롭게 다니게 한다(사용자 요청, 2.0과 같은 방식). 플레이어 둘레에서만 생기고 사라지게 바꾸지 않는다. 수와 서식지는 `scripts/world/spawner.gd`의 `POPULATION`·`habitat()`에 있다.
- 효과음과 음악은 `tools/make_audio.py`가 합성해 `audio/`에 쓴다. 소리를 추가하면 스크립트와 `scripts/audio/sound_manifest.gd`를 함께 고친다.

## 2.11 (feature/2.11-godot)

- 2.1에서 짐승 반응만 바꾼 판이다. 토끼·사슴은 다가가도 달아나지 않고, 맞은 뒤에만 몇 초 동안 불규칙하게(짧게 달리다 크게 꺾기) 달아난다(사용자 요청, 마인크래프트의 겁먹은 짐승처럼). 거리를 재며 곧장 멀어지는 방식으로 되돌리지 않는다. `tests/run_tests.gd`의 `prey_rules()`가 이를 검사한다.
- 버전 문자열은 `project.godot`, `export_presets.cfg`, `scripts/net/net.gd`의 `VERSION`(LAN 연결 확인), 타이틀(`menu.gd`)에 있다. 저장 파일과 형식은 2.1과 같다.

## 2.13 (feature/2.13-godot)

- 동료의 2.12(`479e3e9`) 위에 이어 만든 판이다. 2.12의 물오리·선인장·모래폭풍·대피소·셰이더 변경은 그대로 둔다. 모래폭풍은 사용자 요청으로 24초·불씨 추가 소모 120%다.
- 캐릭터는 `scripts/core/characters.gd`(장점 수치와 `build_body`), 임무는 `scripts/core/missions.gd`(월드의 `tutorial_event`로 진행)에 있다. LAN 자세 데이터의 `"ch"`로 서로의 캐릭터를 맞춘다. 미니맵은 `hud.gd`의 `_draw_minimap`이다.
- 한국어 조사는 `Korean.josa(낱말, "이")`로 붙인다. 줄바꿈되는 한글 글은 `UiKit.keep_words`(낱말 사이 U+2060)로 낱말 중간에서 끊기지 않게 한다.
- 저장은 직전 파일을 `.bak`으로 남기고, 본 파일이 깨지면 백업에서 읽는다. 검증 기록은 [2.13 검증](docs/2.13-QA.ko.md).

## 2.14 (feature/2.14-godot)

- 2.13 위에 이어 만든 PC판이다(안드로이드판 `feature/2.13-android`는 개발에서 잠시 뺌).
- 곁가지는 `scripts/world/twigs.gd`(나무마다 0~3개, 자리, 모양)와 `forest.gd`의 `branch_max`·`twig_bits`(비트 k = k번째 자리)·`twig_mm`(칸별 MultiMesh)에 있다. 가지 수는 숲 배치용 `rng`를 쓰지 않고 `Twigs.count_for(번호, 시드)`로 정한다(같은 시드의 숲 배치를 바꾸지 않기 위해). 꺾는 모습은 `twig_snap.gd`, 손 동작은 `hands.gd`의 `snap`. 저장은 `twigs`(비트)와 예전 `branches`(개수)를 함께 쓴다. LAN `snap` 사건에는 자리 `k`를 담는다.
- LAN에서는 가방·제작·지도·상점·메뉴를 열어도 트리를 멈추지 않고 `state.tick`을 계속한다(방장 시계가 멈추면 동료 시계가 되돌아간다). 동료에게서 온 `split`은 내 기록·임무에 세지 않는다(`split_hit(false)`).
- '세 번의 밤'은 `world.dawn_day`보다 큰 날의 아침만 센다(다시 시작·시계 되감기 제외). 검증 기록은 [2.14 검증](docs/2.14-QA.ko.md).

## 2.15 (feature/2.15-godot)

- 2.14 위에 온라인 방(방 코드, 최대 8명)을 더한 PC판이다. 사용자 조건은 **무료, 계정 없이**.
- `scripts/net/online_room.gd`(트리 뿌리에 붙어 장면을 다시 불러도 산다: `Net.room()`)가 방 코드로 서로 찾고 공유기 구멍을 뚫어 ENet 연결을 연다. 신호는 `mqtt_ws.gd`(공개 MQTT 중계 셋, WebSocket, QoS 0), 암호·코드는 `room_code.gd`, 공인 주소는 `stun.gd`. 연결 뒤에는 LAN과 같은 `net.gd` 흐름이다(`transport`가 "online"/"lan").
- WebRTC 확장(webrtc-native)이나 외부 온라인 라이브러리는 넣지 않았다(다운로드한 네이티브 코드를 실행하지 않음). 바꿀 때도 Godot 기본 기능으로 한다.
- 온라인 방을 바꾸면 `tests/online_test.sh`(검사용 MQTT 중계 `tests/online/mini_broker.gd`를 같은 PC에 띄우고 STUN 없이)와 `tests/lan_test.sh`를 함께 돌린다. 실제 인터넷 너머(서로 다른 공유기)는 이 환경에서 확인할 수 없다. 검증 기록은 [2.15 검증](docs/2.15-QA.ko.md).

## 2.16 (feature/2.16-godot)

- 2.15 위에 짐승·새 7종, 사막 오두막, 집 짓기, 농사, 어종 6개, 함께하기 채팅·닉네임을 더한 PC판이다.
- 덤비는 짐승은 `animal.gd`의 `_badger`, 새는 `flock.gd`의 까치 `_harass`·독수리 `_eagle`. 사람을 칠 때는 `world.player_struck`, 실내 확인은 `world.indoors()`(날씨의 `indoors`). 새 짐승 모양은 `animal_bodies.gd`. 2.11의 '맞은 뒤에만 달아남'은 토끼·사슴 그대로다.
- 사막 오두막과 지은 집은 같은 `world/cabin.gd`(단계 `stage`, 문 `hut_door.gd`)를 쓴다. 짓기 규칙은 `core/building.gd`, 농사 규칙은 `core/farming.gd`(심은 시각으로 자람), 놓기·저장은 `world/builder.gd`(`world.builds`), 밭은 `farm_plot.gd`(충돌 층 8, 플레이어 광선은 1|8). 저장 키 `builds`, LAN 사건 `build`·`house`·`door`·`plot`.
- 닉네임은 `Settings.nickname`과 `core/nickname.gd`, 채팅 화면은 `ui/chat.gd`(`world.chat`, 키 액션 `chat`). `net.gd`의 `roster`(방장이 이름을 다듬어 돌림)와 `chat_msg`(방장이 보낸 사람 번호로 이름을 붙임)를 바꾸면 LAN·온라인 검사를 함께 돌린다.
- 새 소리는 `make_audio.py`의 `sfx216`(따로 씨앗을 둔 난수)으로 만들어 예전 소리가 바뀌지 않는다. 검증 기록은 [2.16 검증](docs/2.16-QA.ko.md).

## 2.17 (feature/2.17-godot)

- 동료의 `improvement/desert-map-clarity`(5477c7e) 위에 음성 대화, 서로 공격, 사람 표시, 함께하기 방장 확인, 짐승 동기화, 집 살림·보관 상자·밭 울타리를 더한 PC판이다. 동료·Codex 브랜치에는 직접 커밋하지 않는다.
- 함께하기에서 보상·자리를 나누는 일은 방장이 정한다: 참가자는 `net.request("*_req", 자료, 답 함수)`로 묻고 방장의 `_answer`가 `_reply`로 답한다. 방장만 보내는 사건은 `Net.HOST_ONLY`에 넣는다(참가자가 보내면 버림). 새 공유 동작을 더할 때도 이 흐름을 쓰고 `tests/lan_test.gd`에 양쪽 검사를 더한다.
- 짐승은 방장만 움직인다(`net._send_herd` → `herd`, 참가자 짐승은 `puppet`). 사람을 칠 때는 `world.strike_player(peer, …)`, 맞힐 때는 `world.hit_animal`.
- 서로 공격 규칙은 `core/pvp.gd`(값과 판정), 방장 확인은 `net.host_hit`. 음성은 `core/adpcm.gd`·`core/voice_rules.gd`(규칙)와 `net/voice.gd`(마이크·재생), 키 액션 `voice`·`mic_toggle`·`people`. 이 환경엔 마이크가 없어 실제 소리는 사람이 확인해야 한다.
- 화덕은 `campfire.gd`의 `hearth`(집 `builds`에 연료로 저장, `world.fires` 저장에서는 뺌), 침대는 `world/bed.gd`(`state.home` → `world.respawn`), 상자는 `world/chest.gd`와 메뉴 `chest` 화면, 비 자람·토끼는 `Farming.rain_between`·`builder._pests`. 2.17 장면만 빨리 돌리려면 `run_tests.gd -- 217`. 검증 기록은 [2.17 검증](docs/2.17-QA.ko.md).

## 2.18 (feature/2.18-godot)

- 2.17(c4f4c80) 위에 2.17 점검 버그 8개, 사용자 개선 15개(main a5c54bd의 `docs/2.17버전 개선필요사항`), 쓰러지면 물건 떨구기를 더한 PC판이다.
- 도구 칸은 `core/hotbar.gd`(얻은 차례, `state.hotbar`), 내구도는 `core/durability.gd`(`state.wear`, `state.broke` → `world.tool_broke`). 도구를 쓰는 곳은 `interact.wear(id)`를 부른다. 들 수 있는 도구 모양은 `core/tool_meshes.gd`(1인칭 `hands.gd`와 동료 `mate.gd` 공용). 맨손처럼 자동 도구를 쓰는지는 `player.hand_like()`로 본다(`held == "hand"`로 비교하지 않는다).
- 나무 베기 판정은 `interact.chop_delay`(0.42초) 뒤에 일어난다. 검사의 `make_world`는 0으로 둔다.
- 밤 짐승: 서리귀·재귀는 `frost_wraith.gd`, 어스름이리·홀림불은 `night_beast.gd`(둘 다 "wraith" 무리, `hurt(from, 힘)`·`banish`·`chill`). 쫓아내는 곳은 `w.hurt(…)`를 부른다(횃불 1, 찌르기 1.5, 던진 창 2, 총 3). 생기는 수는 `spawner._wraiths`.
- 꽂은 횃불은 `world/standing_torch.gd`(`world.torches`, 충돌 층 8), `world.plant_torch`·`take_torch`, LAN `torch_plant`·`torch_req`·`torch_take`(방장만), 저장 `torches`. `world.fire_sources()`에 들어가 밤 짐승을 막는다.
- 음성 마이크는 `AudioServer.set_input_device_active`·`get_input_frames`로 직접 읽는다(`voice.direct`). `AudioStreamMicrophone`+캡처 버스는 직접 읽기가 안 될 때만 쓴다(시계 어긋남으로 지연이 쌓임). 받는 쪽 따라잡기는 `VoiceRules.keep_packet`.
- 손·팔 모양은 `hands.HAND_LAYER`(층 20)에만 그린다. 손에 든 횃불 빛은 그 층을 비추지 않는다. 작은 불꽃은 `local_coords = true`로 써야 크기가 노드를 따른다.
- 쓰러지면 `state.death_drop`(가방과 도구)을 `world._on_death`가 그 자리에 떨군다. 바닥 물건·LAN·저장의 물건 이름 확인은 `Items.storable`(물건과 도구).
- 2.18 장면만 빨리 돌리려면 `run_tests.gd -- 218`, 화면은 `capture.gd -- <폴더> s218`. 검증 기록은 [2.18 검증](docs/2.18-QA.ko.md).

## 2.19 (feature/2.19-godot)

- 2.18(f82ea81) 위에 2.18 점검 버그 11개와 추가 요청 4개(맨손 곁가지, 떨어진 물건 반짝임, 그루터기, 까마귀·허수아비)를 더한 PC판이다.
- 밤 짐승은 벽을 세운 집 안에 들지 못한다(`world.keep_out_of_cabins` → `cabin.push_out`). 새 밤 짐승이나 사람을 치는 것을 더하면 `world.indoors()`일 때 막는다.
- 나무를 누르면 베는지 꺾는지는 `forest.will_chop(i)` 하나로 정한다(안내 `forest.actions`와 `interact._tree`가 같이 쓴다). 맨손이면 곁가지부터 꺾는다(사용자 요청).
- 떨어진 물건은 남은 시간(`life_left`)과 도구 닳음(`wear`, -1 = 새것)을 함께 다닌다: `spawn_pickup(…, life, wear)`, 저장 `l`·`w`, LAN `pickup_add`·`bag_drop`·`pickup_req` 답. 도구를 떨구는 곳은 `state.wear`를 바닥 물건으로 옮기고, 줍는 곳은 `world._take_with_wear`를 거친다. 이미 가진 도구를 지우지 않는다.
- 떨어진 물건 테두리는 `shaders/pickup_outline.gdshader`(메시의 `material_overlay`, 인스턴스 값 `center`·`phase`).
- 까마귀가 밭을 쪼는 것은 방장·혼자만 판단한다(`builder._bird_raids`, `flock.start_raid`/`end_raid`/`_raid`). 까마귀 떼는 여전히 PC마다 따로라 참가자에게는 작물 변화와 알림만 간다. 허수아비는 밭 붙이기 `scarecrow`(`Building.SCARECROW_RANGE`).
- 채집물 배치판은 `scatter.LAYOUT`(지금 2). 풀·채집물 비율을 바꾸면 LAYOUT을 올리고 `_generate`에 예전 값을 남겨 `remap_saved`가 옛 저장을 옮기게 한다. 저장 키 `scatter_layout`.
- 2.19 장면만 빨리 돌리려면 `run_tests.gd -- 219`, 화면은 `capture.gd -- <폴더> s219`. 검증 기록은 [2.19 검증](docs/2.19-QA.ko.md).
