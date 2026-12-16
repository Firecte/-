class_name Records
extends RefCounted
## 개인 기록(1.6의 개인 기록을 2.1 방식으로): 가장 오래 버틴 날, 가장 빠른 봉화 완성, 모두 합친 수.
## 저장 파일과 따로 user://records.json에 둔다. 새 숲을 시작해도 남는다.

const PATH := "user://records.json"

## 검사는 다른 파일을 쓴다.
static var path := PATH


static func read() -> Dictionary:
	var d := {"best_day": 0, "fastest_end": 0, "endings": 0, "felled": 0, "hunted": 0, "birds": 0, "fish": 0, "deaths": 0}
	if not FileAccess.file_exists(path):
		return d
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return d
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		for k in d:
			d[k] = maxi(0, int((parsed as Dictionary).get(k, d[k])))
	return d


static func write(d: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


static func note_day(day: int) -> void:
	var d := read()
	if day - 1 > int(d.best_day):
		d.best_day = day - 1
		write(d)


## 세 봉화대를 모두 밝혔을 때
static func finish(s: SurvivalState) -> void:
	var d := read()
	d.endings = int(d.endings) + 1
	var day := s.day_number()
	if int(d.fastest_end) == 0 or day < int(d.fastest_end):
		d.fastest_end = day
	for k in ["felled", "hunted", "birds", "fish"]:
		d[k] = int(d[k]) + int(s.stats.get(k, 0))
	write(d)


static func note_death() -> void:
	var d := read()
	d.deaths = int(d.deaths) + 1
	write(d)


static func lines() -> Array[String]:
	var d := read()
	var out: Array[String] = []
	out.append("가장 오래 버틴 날  %d일" % int(d.best_day))
	out.append("가장 빠른 봉화 완성  %s" % ("%d일차" % int(d.fastest_end) if int(d.fastest_end) > 0 else "아직 없음"))
	out.append("숲을 되살린 횟수  %d번" % int(d.endings))
	out.append("벤 나무 %d · 사냥 %d · 새 %d · 물고기 %d" % [int(d.felled), int(d.hunted), int(d.birds), int(d.fish)])
	return out
