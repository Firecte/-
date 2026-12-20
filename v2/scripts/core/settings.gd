class_name Settings
extends RefCounted
## 사용자 설정. 내 PC의 user:// 폴더에 저장된다.

const PATH := "user://settings.cfg"
## 검사는 다른 파일을 쓴다.
static var path := PATH
const WINDOW_MODES := ["windowed", "fullscreen", "borderless"]
const WINDOW_LABELS := ["창 모드", "전체 화면", "테두리 없는 창"]
const FPS_CAPS := [0, 30, 60, 120, 144]

static var sensitivity := 1.0
static var pad_sensitivity := 1.0
static var invert_y := false
static var volume := 0.8
static var music := 0.7
static var sfx := 0.9
static var ambience := 0.8
static var fov := 75.0
static var quality := "high"
static var window_mode := "windowed"
static var render_scale := 1.0
static var vsync := true
static var max_fps := 0
static var show_tutorial := true
static var hit_shake := true
static var show_hints := true
static var show_minimap := true
## 마지막으로 고른 캐릭터 (새 숲·LAN 참가 때 먼저 골라 둔다)
static var character := "dodam"
## 2.16 함께하기 닉네임(처음 함께하기에 들어갈 때 정한다. 빈 글이면 아직 안 정함)
static var nickname := ""
static var binds := {}
## 2.17 방장이 연 숲에서 서로 공격하기(방장의 설정이 모두에게 간다)
static var pvp := true
## 2.17 글자·창 크기 배율(1.0 ~ 1.25. 1280×720 기준 화면에 겹치지 않는 데까지)
static var ui_scale := 1.0
## 2.17 음성: "ptt"(누르고 말하기) 또는 "open"(마이크 계속 켜기)
static var mic_mode := "ptt"
static var voice_volume := 1.0
## 가까운 사람 목소리가 더 크게(끄면 모두 같은 크기)
static var voice_near := true
## 사람별 음량(닉네임 → 0 ~ 2)과 음소거(닉네임 → true)
static var voice_people := {}
static var voice_muted := {}
## 계속 켜기에서 말소리로 볼 크기(낮을수록 작은 소리도 보낸다)
static var mic_gate := 0.012
## 마이크 장치 이름("Default"는 기본 장치)
static var mic_device := "Default"


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	sensitivity = clampf(float(cfg.get_value("input", "sensitivity", 1.0)), 0.2, 3.0)
	pad_sensitivity = clampf(float(cfg.get_value("input", "pad_sensitivity", 1.0)), 0.3, 3.0)
	invert_y = bool(cfg.get_value("input", "invert_y", false))
	var b: Variant = cfg.get_value("input", "binds", {})
	binds = b if b is Dictionary else {}
	volume = clampf(float(cfg.get_value("audio", "volume", 0.8)), 0.0, 1.0)
	music = clampf(float(cfg.get_value("audio", "music", 0.7)), 0.0, 1.0)
	sfx = clampf(float(cfg.get_value("audio", "sfx", 0.9)), 0.0, 1.0)
	ambience = clampf(float(cfg.get_value("audio", "ambience", 0.8)), 0.0, 1.0)
	fov = clampf(float(cfg.get_value("video", "fov", 75.0)), 60.0, 100.0)
	quality = "low" if str(cfg.get_value("video", "quality", "high")) == "low" else "high"
	var wm := str(cfg.get_value("video", "window_mode", "windowed"))
	window_mode = wm if wm in WINDOW_MODES else "windowed"
	render_scale = clampf(float(cfg.get_value("video", "render_scale", 1.0)), 0.5, 1.0)
	vsync = bool(cfg.get_value("video", "vsync", true))
	var cap := int(cfg.get_value("video", "max_fps", 0))
	max_fps = cap if cap in FPS_CAPS else 0
	hit_shake = bool(cfg.get_value("game", "hit_shake", true))
	show_tutorial = bool(cfg.get_value("game", "show_tutorial", true))
	show_hints = bool(cfg.get_value("game", "show_hints", true))
	show_minimap = bool(cfg.get_value("game", "show_minimap", true))
	character = Characters.valid(str(cfg.get_value("game", "character", "dodam")))
	nickname = Nickname.clean(str(cfg.get_value("game", "nickname", "")))
	pvp = bool(cfg.get_value("game", "pvp", true))
	ui_scale = clampf(float(cfg.get_value("video", "ui_scale", 1.0)), 1.0, 1.25)
	var mm := str(cfg.get_value("voice", "mic_mode", "ptt"))
	mic_mode = mm if mm in ["ptt", "open", "off"] else "ptt"
	voice_volume = clampf(float(cfg.get_value("voice", "volume", 1.0)), 0.0, 2.0)
	voice_near = bool(cfg.get_value("voice", "near", true))
	mic_gate = clampf(float(cfg.get_value("voice", "gate", 0.012)), 0.003, 0.06)
	mic_device = str(cfg.get_value("voice", "device", "Default"))
	voice_people = {}
	var vp: Variant = cfg.get_value("voice", "people", {})
	if vp is Dictionary:
		for k in vp:
			voice_people[str(k)] = clampf(float(vp[k]), 0.0, 2.0)
	voice_muted = {}
	var vm: Variant = cfg.get_value("voice", "muted", {})
	if vm is Dictionary:
		for k in vm:
			if bool(vm[k]):
				voice_muted[str(k)] = true


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("input", "sensitivity", sensitivity)
	cfg.set_value("input", "pad_sensitivity", pad_sensitivity)
	cfg.set_value("input", "invert_y", invert_y)
	cfg.set_value("input", "binds", binds)
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "sfx", sfx)
	cfg.set_value("audio", "ambience", ambience)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("video", "quality", quality)
	cfg.set_value("video", "window_mode", window_mode)
	cfg.set_value("video", "render_scale", render_scale)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "max_fps", max_fps)
	cfg.set_value("game", "hit_shake", hit_shake)
	cfg.set_value("game", "show_tutorial", show_tutorial)
	cfg.set_value("game", "show_hints", show_hints)
	cfg.set_value("game", "show_minimap", show_minimap)
	cfg.set_value("game", "character", character)
	cfg.set_value("game", "nickname", nickname)
	cfg.set_value("game", "pvp", pvp)
	cfg.set_value("video", "ui_scale", ui_scale)
	cfg.set_value("voice", "mic_mode", mic_mode)
	cfg.set_value("voice", "volume", voice_volume)
	cfg.set_value("voice", "near", voice_near)
	cfg.set_value("voice", "gate", mic_gate)
	cfg.set_value("voice", "device", mic_device)
	cfg.set_value("voice", "people", voice_people)
	cfg.set_value("voice", "muted", voice_muted)
	cfg.save(path)


## 창 모드, 수직 동기화, 프레임 제한, 3D 렌더 배율을 바로 적용한다.
static func apply_display(viewport: Viewport) -> void:
	if DisplayServer.get_name() == "headless":
		return
	match window_mode:
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = max_fps
	if viewport != null:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if render_scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
		viewport.scaling_3d_scale = render_scale
		# 2.17: 글자·창 크기(화면 위 글과 창 전체를 키운다. 3D 화면은 그대로)
		var win := viewport.get_window()
		if win != null:
			win.content_scale_factor = ui_scale


static func toggle_fullscreen(viewport: Viewport) -> void:
	window_mode = "windowed" if window_mode != "windowed" else "fullscreen"
	apply_display(viewport)
	save_settings()


## 소리 묶음(버스)을 만들고 음량을 맞춘다: 전체, 음악, 효과음, 주변 소리.
static func apply_audio() -> void:
	for bus in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, volume)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(0.0001, music)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(0.0001, sfx)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), linear_to_db(maxf(0.0001, ambience)))


## 2.17 사람별 음성 크기(닉네임으로 기억한다. 기본 1)
static func voice_of(name: String) -> float:
	return float(voice_people.get(name, 1.0))


static func is_muted(name: String) -> bool:
	return bool(voice_muted.get(name, false))
