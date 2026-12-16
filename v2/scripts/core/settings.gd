class_name Settings
extends RefCounted
## 사용자 설정. 내 PC의 user:// 폴더에 저장된다.

const PATH := "user://settings.cfg"

static var sensitivity := 1.0
static var volume := 0.8
static var fov := 75.0
static var quality := "high"


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	sensitivity = clampf(float(cfg.get_value("input", "sensitivity", 1.0)), 0.2, 3.0)
	volume = clampf(float(cfg.get_value("audio", "volume", 0.8)), 0.0, 1.0)
	fov = clampf(float(cfg.get_value("video", "fov", 75.0)), 60.0, 100.0)
	quality = "low" if str(cfg.get_value("video", "quality", "high")) == "low" else "high"


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("input", "sensitivity", sensitivity)
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("video", "quality", quality)
	cfg.save(PATH)
