class_name UiKit
extends RefCounted
## 화면 표시에 쓰는 글꼴, 색, 패널, 막대, 아이콘을 한곳에 모은다.

const EMBER := Color(1.0, 0.58, 0.2)
const EMBER_HOT := Color(1.0, 0.8, 0.42)
const LIFE := Color(0.93, 0.42, 0.42)
const WARM := Color(0.98, 0.82, 0.45)
const COLD := Color(0.62, 0.86, 1.0)
const TEXT := Color(1.0, 0.97, 0.9)
const DIM := Color(0.78, 0.76, 0.7)
const GOOD := Color(0.55, 0.9, 0.62)
const PANEL := Color(0.05, 0.08, 0.1, 0.84)
const PANEL_EDGE := Color(1.0, 0.62, 0.28, 0.35)

static var _title: Font
static var _body: Font
static var _styles := {}


static func title_font() -> Font:
	if _title == null:
		_title = _load("res://fonts/GowunBatang-Bold.ttf")
	return _title


static func body_font() -> Font:
	if _body == null:
		_body = _load("res://fonts/GowunDodum-Regular.ttf")
	return _body


static func _load(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f: Font = load(path)
		if f != null:
			return f
	return ThemeDB.fallback_font


static func panel_style(fill: Color = PANEL, edge: Color = PANEL_EDGE, radius: int = 14) -> StyleBoxFlat:
	# 사라지는 알림처럼 투명도가 매 프레임 바뀌어도 캐시가 끝없이 늘지 않도록 투명도를 계단으로 맞춘다.
	fill.a = snappedf(fill.a, 0.025)
	edge.a = snappedf(edge.a, 0.025)
	var key := "%s|%s|%d" % [fill, edge, radius]
	if _styles.has(key):
		return _styles[key]
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(2 if edge.a > 0.0 else 0)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 6
	s.anti_aliasing = true
	_styles[key] = s
	return s


## 한글 낱말이 줄 끝에서 둘로 쪼개지지 않게 한다. 글자 사이에 보이지 않는 이음표(U+2060)를 넣어
## 띄어쓰기에서만 줄이 바뀐다(Godot의 기본 줄바꿈은 한글 글자 사이 어디서나 끊는다).
const JOIN := "\u2060"
const NBSP := "\u00a0"


static func keep_words(s: String) -> String:
	if s.is_empty():
		return s
	var out := PackedStringArray()
	var n := s.length()
	for i in n:
		var c := s[i]
		out.append(c)
		if i + 1 < n:
			var a := s.unicode_at(i)
			var b := s.unicode_at(i + 1)
			if not _space(a) and not _space(b) and (_hangul(a) or _hangul(b)):
				out.append(JOIN)
	return "".join(out)


## "벤 나무 0  ·  사냥 0"처럼 ·로 나눈 항목은 항목 안에서 줄이 바뀌지 않게 한다.
static func keep_items(s: String) -> String:
	var out := PackedStringArray()
	for line in s.split("\n"):
		var sep := "  ·  " if line.contains("  ·  ") else " · "
		var parts := line.replace("  ·  ", " · ").split(" · ")
		for i in parts.size():
			parts[i] = keep_words(parts[i].strip_edges()).replace(" ", NBSP)
		out.append(sep.join(parts))
	return "\n".join(out)


static func _hangul(c: int) -> bool:
	return (c >= 0xAC00 and c <= 0xD7A3) or (c >= 0x3131 and c <= 0x318E)


static func _space(c: int) -> bool:
	return c == 32 or c == 10 or c == 9 or c == 0xA0


static func panel(ci: CanvasItem, rect: Rect2, fill: Color = PANEL, edge: Color = PANEL_EDGE, radius: int = 14) -> void:
	ci.draw_style_box(panel_style(fill, edge, radius), rect)


static func text(ci: CanvasItem, s: String, pos: Vector2, size: int, col: Color, font: Font = null, shadow: bool = true) -> void:
	var f := font if font != null else body_font()
	if shadow:
		ci.draw_string(f, pos + Vector2(1, 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.6 * col.a))
	ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func text_center(ci: CanvasItem, s: String, center_x: float, y: float, size: int, col: Color, font: Font = null) -> void:
	var f := font if font != null else body_font()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	text(ci, s, Vector2(center_x - w * 0.5, y), size, col, f)


static func text_width(s: String, size: int, font: Font = null) -> float:
	var f := font if font != null else body_font()
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func bar(ci: CanvasItem, rect: Rect2, value: float, col: Color, back: Color = Color(0.16, 0.16, 0.18, 0.9)) -> void:
	var r := int(rect.size.y * 0.5)
	ci.draw_style_box(panel_style(back, Color(0, 0, 0, 0), r), rect)
	var v := clampf(value, 0.0, 1.0)
	if v > 0.0:
		var fill := Rect2(rect.position, Vector2(maxf(rect.size.y, rect.size.x * v), rect.size.y))
		ci.draw_style_box(panel_style(col, Color(0, 0, 0, 0), r), fill)
		var shine := Rect2(fill.position + Vector2(r * 0.5, 1), Vector2(maxf(0.0, fill.size.x - r), maxf(1.0, rect.size.y * 0.28)))
		ci.draw_rect(shine, Color(1, 1, 1, 0.18))


## 불꽃 모양. 불씨 게이지와 버튼에 쓴다.
static func flame(ci: CanvasItem, c: Vector2, s: float, col: Color, t: float = 0.0) -> void:
	var sway := sin(t * 7.0) * 0.08
	var pts := PackedVector2Array()
	for i in 24:
		var a := float(i) / 24.0 * TAU
		var r := 0.5 + 0.5 * pow(absf(sin(a * 0.5)), 1.6)
		var p := Vector2(sin(a) * 0.55 * r, -cos(a) * r)
		p.x += sway * (1.0 - (p.y + 1.0) * 0.5)
		pts.append(c + p * s)
	ci.draw_colored_polygon(pts, col)
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(c + (p - c) * 0.5 + Vector2(0, s * 0.22))
	ci.draw_colored_polygon(inner, col.lightened(0.5))


static func heart(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := float(i) / 32.0 * TAU
		var x := 16.0 * pow(sin(a), 3.0)
		var y := 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
		pts.append(c + Vector2(x, -y) * s / 34.0)
	ci.draw_colored_polygon(pts, col)


static func thermo(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_rect(Rect2(c + Vector2(-s * 0.12, -s * 0.5), Vector2(s * 0.24, s * 0.7)), col)
	ci.draw_circle(c + Vector2(0, s * 0.28), s * 0.22, col)


## 소지품 아이콘을 도형으로 그린다. 그림 파일 없이도 종류가 한눈에 구분된다.
static func icon(ci: CanvasItem, id: String, c: Vector2, s: float) -> void:
	var col := Items.color(id)
	match id:
		"branch":
			ci.draw_line(c + Vector2(-0.45, 0.4) * s, c + Vector2(0.45, -0.4) * s, col, s * 0.16, true)
			ci.draw_line(c + Vector2(0.05, -0.05) * s, c + Vector2(0.05, -0.42) * s, col, s * 0.1, true)
			ci.draw_circle(c + Vector2(0.05, -0.45) * s, s * 0.1, Color(0.4, 0.6, 0.3))
		"pinecone":
			_ellipse(ci, c, Vector2(0.32, 0.45) * s, col)
			for i in 4:
				var y := (-0.25 + i * 0.17) * s
				ci.draw_line(c + Vector2(-0.25 * s, y), c + Vector2(0.25 * s, y + 0.08 * s), col.darkened(0.4), maxf(1.0, s * 0.06))
		"spark":
			ci.draw_circle(c, s * 0.42, Color(col, 0.25))
			_star(ci, c, s * 0.42, s * 0.14, col)
			ci.draw_circle(c, s * 0.1, Color(1, 0.95, 0.8))
		"charcoal":
			var pts := PackedVector2Array([c + Vector2(-0.42, 0.1) * s, c + Vector2(-0.2, -0.35) * s,
				c + Vector2(0.3, -0.3) * s, c + Vector2(0.45, 0.15) * s, c + Vector2(0.05, 0.4) * s])
			ci.draw_colored_polygon(pts, col)
			ci.draw_circle(c + Vector2(0.1, 0.05) * s, s * 0.07, EMBER)
			ci.draw_circle(c + Vector2(-0.15, -0.1) * s, s * 0.05, EMBER)
		"resin":
			_drop(ci, c, s, col)
		"fish_oil":
			ci.draw_rect(Rect2(c + Vector2(-0.28, -0.1) * s, Vector2(0.56, 0.5) * s), col)
			ci.draw_rect(Rect2(c + Vector2(-0.1, -0.38) * s, Vector2(0.2, 0.3) * s), col.darkened(0.2))
			ci.draw_rect(Rect2(c + Vector2(-0.14, -0.46) * s, Vector2(0.28, 0.1) * s), Color(0.45, 0.3, 0.2))
		"tallow":
			ci.draw_rect(Rect2(c + Vector2(-0.4, -0.22) * s, Vector2(0.8, 0.48) * s), col)
			ci.draw_rect(Rect2(c + Vector2(-0.4, -0.22) * s, Vector2(0.8, 0.12) * s), col.lightened(0.3))
		"berry":
			for o in [Vector2(-0.16, 0.08), Vector2(0.16, 0.08), Vector2(0.0, -0.14)]:
				ci.draw_circle(c + o * s, s * 0.2, col)
			ci.draw_circle(c + Vector2(-0.05, -0.2) * s, s * 0.05, Color(1, 1, 1, 0.6))
		"meat", "cooked":
			_ellipse(ci, c + Vector2(-0.08, -0.05) * s, Vector2(0.32, 0.26) * s, col)
			ci.draw_line(c + Vector2(0.12, 0.08) * s, c + Vector2(0.42, 0.36) * s, Color(0.95, 0.9, 0.8), s * 0.12, true)
		"fish", "grilled_fish":
			_ellipse(ci, c + Vector2(-0.08, 0), Vector2(0.36, 0.2) * s, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.22, 0) * s, c + Vector2(0.48, -0.2) * s, c + Vector2(0.48, 0.2) * s]), col.darkened(0.15))
			ci.draw_circle(c + Vector2(-0.28, -0.04) * s, s * 0.04, Color(0.1, 0.1, 0.1))
		"stone":
			var gem := PackedVector2Array()
			for i in 6:
				var a := float(i) / 6.0 * TAU + PI / 6.0
				gem.append(c + Vector2(cos(a), sin(a)) * s * 0.42)
			ci.draw_circle(c, s * 0.5, Color(col, 0.22))
			ci.draw_colored_polygon(gem, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.2, -0.2) * s, c + Vector2(0.05, -0.3) * s, c]), Color(1, 0.85, 0.6, 0.8))
		"log":
			ci.draw_rect(Rect2(c + Vector2(-0.45, -0.2) * s, Vector2(0.8, 0.4) * s), Color(0.42, 0.29, 0.18))
			_ellipse(ci, c + Vector2(0.35, 0) * s, Vector2(0.12, 0.2) * s, Color(0.85, 0.68, 0.45))
			_ellipse(ci, c + Vector2(0.35, 0) * s, Vector2(0.05, 0.09) * s, Color(0.65, 0.48, 0.3))
		"rock", "sulfur":
			var rp := PackedVector2Array([c + Vector2(-0.42, 0.25) * s, c + Vector2(-0.3, -0.18) * s, c + Vector2(0.05, -0.36) * s,
				c + Vector2(0.4, -0.12) * s, c + Vector2(0.42, 0.28) * s])
			ci.draw_colored_polygon(rp, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.3, -0.18) * s, c + Vector2(0.05, -0.36) * s, c + Vector2(-0.02, -0.05) * s]), col.lightened(0.25))
		"fiber":
			for i in 5:
				var x := (-0.24 + i * 0.12) * s
				ci.draw_line(c + Vector2(x, 0.42 * s), c + Vector2(x * 1.4, -0.42 * s), col.darkened(i * 0.05), maxf(1.5, s * 0.07), true)
			ci.draw_rect(Rect2(c + Vector2(-0.24, -0.02) * s, Vector2(0.48, 0.1) * s), Color(0.5, 0.36, 0.2))
		"hide":
			var hp := PackedVector2Array([c + Vector2(-0.4, -0.3) * s, c + Vector2(0.0, -0.22) * s, c + Vector2(0.42, -0.32) * s,
				c + Vector2(0.32, 0.05) * s, c + Vector2(0.44, 0.36) * s, c + Vector2(-0.02, 0.26) * s, c + Vector2(-0.44, 0.38) * s, c + Vector2(-0.3, 0.0) * s])
			ci.draw_colored_polygon(hp, col)
		"feather":
			_ellipse(ci, c, Vector2(0.16, 0.42) * s, col)
			ci.draw_line(c + Vector2(0, 0.46) * s, c + Vector2(0, -0.4) * s, Color(0.9, 0.88, 0.8), maxf(1.0, s * 0.05))
		"scrap":
			ci.draw_rect(Rect2(c + Vector2(-0.4, -0.05) * s, Vector2(0.6, 0.35) * s), col)
			ci.draw_line(c + Vector2(-0.3, -0.3) * s, c + Vector2(0.42, 0.1) * s, Color(0.55, 0.55, 0.55), s * 0.12)
			ci.draw_circle(c + Vector2(0.25, -0.25) * s, s * 0.14, Color(0.3, 0.3, 0.32))
		"powder":
			_ellipse(ci, c + Vector2(0, 0.08) * s, Vector2(0.34, 0.34) * s, col)
			ci.draw_rect(Rect2(c + Vector2(-0.1, -0.42) * s, Vector2(0.2, 0.2) * s), Color(0.5, 0.36, 0.2))
		"bullet":
			for o in [Vector2(-0.22, 0.1), Vector2(0.18, 0.12), Vector2(-0.02, -0.2)]:
				ci.draw_circle(c + o * s, s * 0.17, col)
				ci.draw_circle(c + (o + Vector2(-0.05, -0.05)) * s, s * 0.05, Color(1, 1, 1, 0.5))
		"spear":
			ci.draw_line(c + Vector2(-0.45, 0.45) * s, c + Vector2(0.3, -0.3) * s, Color(0.55, 0.4, 0.25), s * 0.1, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.48, -0.48) * s, c + Vector2(0.18, -0.32) * s, c + Vector2(0.32, -0.18) * s]), Color(0.6, 0.6, 0.62))
		"torch":
			ci.draw_line(c + Vector2(-0.3, 0.45) * s, c + Vector2(0.12, -0.1) * s, Color(0.5, 0.36, 0.22), s * 0.12, true)
			flame(ci, c + Vector2(0.18, -0.2) * s, s * 0.32, EMBER)
		"cactus":
			ci.draw_rect(Rect2(c + Vector2(-0.12, -0.42) * s, Vector2(0.24, 0.84) * s), col)
			ci.draw_rect(Rect2(c + Vector2(-0.38, -0.12) * s, Vector2(0.26, 0.12) * s), col)
			ci.draw_rect(Rect2(c + Vector2(-0.38, -0.32) * s, Vector2(0.12, 0.3) * s), col)
			ci.draw_circle(c + Vector2(0, -0.44) * s, s * 0.08, Color(0.95, 0.5, 0.6))
		"axe", "pickaxe", "knife", "shovel":
			ci.draw_line(c + Vector2(-0.38, 0.42) * s, c + Vector2(0.25, -0.3) * s, Color(0.55, 0.4, 0.25), s * 0.11, true)
			match id:
				"axe":
					ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.05, -0.42) * s, c + Vector2(0.45, -0.25) * s, c + Vector2(0.38, 0.05) * s, c + Vector2(0.15, -0.12) * s]), Color(0.6, 0.6, 0.62))
				"pickaxe":
					ci.draw_line(c + Vector2(-0.12, -0.42) * s, c + Vector2(0.48, 0.0) * s, Color(0.6, 0.6, 0.62), s * 0.12, true)
				"knife":
					ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.1, -0.15) * s, c + Vector2(0.48, -0.48) * s, c + Vector2(0.25, -0.05) * s]), Color(0.7, 0.7, 0.72))
				"shovel":
					_ellipse(ci, c + Vector2(0.32, -0.36) * s, Vector2(0.16, 0.13) * s, Color(0.6, 0.46, 0.3))
		"rod":
			ci.draw_line(c + Vector2(-0.42, 0.42) * s, c + Vector2(0.42, -0.42) * s, Color(0.55, 0.4, 0.25), s * 0.08, true)
			ci.draw_line(c + Vector2(0.42, -0.42) * s, c + Vector2(0.42, 0.2) * s, Color(0.9, 0.9, 0.9, 0.7), 1.0)
			ci.draw_circle(c + Vector2(0.42, 0.24) * s, s * 0.07, Color(0.9, 0.3, 0.2))
		"net":
			ci.draw_line(c + Vector2(-0.42, 0.42) * s, c + Vector2(0.0, 0.0) * s, Color(0.55, 0.4, 0.25), s * 0.08, true)
			ci.draw_arc(c + Vector2(0.18, -0.18) * s, s * 0.26, 0, TAU, 20, Color(0.55, 0.4, 0.25), maxf(1.5, s * 0.06))
			_ellipse(ci, c + Vector2(0.18, -0.18) * s, Vector2(0.22, 0.22) * s, Color(1, 1, 1, 0.25))
		"basket":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.42, -0.1) * s, c + Vector2(0.42, -0.1) * s, c + Vector2(0.3, 0.4) * s, c + Vector2(-0.3, 0.4) * s]), Color(0.68, 0.52, 0.3))
			ci.draw_arc(c + Vector2(0, -0.1) * s, s * 0.32, PI, TAU, 12, Color(0.55, 0.4, 0.25), maxf(1.5, s * 0.07))
		"gun":
			# 어두운 칸에서도 보이게 총신은 밝은 쇠색, 개머리판은 밝은 나무색 (2.12까지는 거의 검게 보였다)
			ci.draw_line(c + Vector2(-0.46, 0.22) * s, c + Vector2(0.48, -0.2) * s, Color(0.72, 0.74, 0.78), s * 0.11, true)
			ci.draw_line(c + Vector2(0.3, -0.12) * s, c + Vector2(0.3, -0.24) * s, Color(0.72, 0.74, 0.78), s * 0.06, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.48, 0.14) * s, c + Vector2(-0.1, 0.0) * s, c + Vector2(-0.06, 0.14) * s, c + Vector2(-0.4, 0.38) * s]), Color(0.78, 0.52, 0.3))
		"carrot_seed", "seed_potato", "corn_seed", "pumpkin_seed":
			# 씨앗 주머니
			_ellipse(ci, c + Vector2(0, 0.1) * s, Vector2(0.34, 0.32) * s, Color(0.78, 0.66, 0.46))
			ci.draw_rect(Rect2(c + Vector2(-0.14, -0.36) * s, Vector2(0.28, 0.2) * s), Color(0.7, 0.58, 0.4))
			ci.draw_line(c + Vector2(-0.18, -0.18) * s, c + Vector2(0.18, -0.18) * s, Color(0.45, 0.3, 0.18), maxf(1.5, s * 0.06))
			ci.draw_circle(c + Vector2(0, 0.12) * s, s * 0.14, col)
		"carrot":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.12, -0.2) * s, c + Vector2(0.12, -0.2) * s, c + Vector2(0.0, 0.46) * s]), col)
			for o in [-0.12, 0.0, 0.12]:
				ci.draw_line(c + Vector2(0, -0.2) * s, c + Vector2(o, -0.46) * s, Color(0.3, 0.6, 0.25), maxf(1.5, s * 0.07), true)
		"potato", "baked_potato":
			_ellipse(ci, c, Vector2(0.4, 0.28) * s, col)
			for o in [Vector2(-0.15, -0.05), Vector2(0.12, 0.08), Vector2(0.02, -0.12)]:
				ci.draw_circle(c + o * s, s * 0.035, col.darkened(0.35))
		"corn", "roast_corn":
			_ellipse(ci, c + Vector2(0.04, 0) * s, Vector2(0.18, 0.4) * s, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.2, 0.45) * s, c + Vector2(-0.16, -0.1) * s, c + Vector2(0.0, 0.3) * s]), Color(0.45, 0.65, 0.25))
		"pumpkin", "pumpkin_roast":
			for o in [-0.16, 0.0, 0.16]:
				_ellipse(ci, c + Vector2(o, 0.06) * s, Vector2(0.2, 0.32) * s, col.darkened(absf(o)))
			ci.draw_line(c + Vector2(0, -0.24) * s, c + Vector2(0.06, -0.42) * s, Color(0.35, 0.4, 0.15), maxf(1.5, s * 0.08), true)
		"hoe":
			ci.draw_line(c + Vector2(-0.38, 0.42) * s, c + Vector2(0.25, -0.3) * s, Color(0.55, 0.4, 0.25), s * 0.11, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.18, -0.36) * s, c + Vector2(0.46, -0.3) * s, c + Vector2(0.44, -0.04) * s, c + Vector2(0.3, -0.2) * s]), Color(0.6, 0.6, 0.62))
		"hand":
			ci.draw_rect(Rect2(c + Vector2(-0.24, -0.1) * s, Vector2(0.44, 0.42) * s), Color(0.86, 0.66, 0.52))
			for i in 4:
				ci.draw_rect(Rect2(c + Vector2(-0.24 + i * 0.11, -0.4) * s, Vector2(0.09, 0.32) * s), Color(0.86, 0.66, 0.52))
			ci.draw_rect(Rect2(c + Vector2(0.2, -0.02) * s, Vector2(0.18, 0.1) * s), Color(0.86, 0.66, 0.52))
		_:
			ci.draw_circle(c, s * 0.35, col)


static func _ellipse(ci: CanvasItem, c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := float(i) / 20.0 * TAU
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	ci.draw_colored_polygon(pts, col)


static func _drop(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := float(i) / 28.0 * TAU
		var p := Vector2(sin(a) * pow(absf(sin(a * 0.5)), 1.3) * 0.42, -cos(a) * 0.46)
		pts.append(c + p * s)
	ci.draw_colored_polygon(pts, col)
	ci.draw_circle(c + Vector2(-0.08, 0.05) * s, s * 0.06, Color(1, 1, 1, 0.5))


static func _star(ci: CanvasItem, c: Vector2, outer: float, inner: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := float(i) / 8.0 * TAU - PI * 0.5
		pts.append(c + Vector2(cos(a), sin(a)) * (outer if i % 2 == 0 else inner))
	ci.draw_colored_polygon(pts, col)


## 2.16: 지도에 보이는 내가 지은 집(나무색 지붕). done이 아니면(짓는 중) 흐리게.
static func house(ci: CanvasItem, c: Vector2, scale: float = 1.0, done: bool = true) -> void:
	var ink := Color(0.16, 0.1, 0.06, 0.95 if done else 0.6)
	var wood := Color(0.93, 0.66, 0.38) if done else Color(0.75, 0.62, 0.5, 0.7)
	ci.draw_circle(c, 10 * scale, ink)
	ci.draw_rect(Rect2(c + Vector2(-5, -1) * scale, Vector2(10, 7) * scale), wood)
	ci.draw_rect(Rect2(c + Vector2(-1.5, 2) * scale, Vector2(3, 5) * scale), ink)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 0) * scale, c + Vector2(0, -7) * scale, c + Vector2(8, 0) * scale]), wood)


## 지도와 나침반에서 같은 모양으로 보이는 청록색 오두막(2.16 전에는 천막).
static func shelter(ci: CanvasItem, c: Vector2, scale: float = 1.0) -> void:
	var ink := Color("102c31")
	var mint := Color("73f4dc")
	ci.draw_circle(c, 10 * scale, ink)
	ci.draw_rect(Rect2(c + Vector2(-5, -1) * scale, Vector2(10, 7) * scale), mint)
	ci.draw_rect(Rect2(c + Vector2(-2, 2) * scale, Vector2(4, 5) * scale), ink)
	ci.draw_polyline(PackedVector2Array([c + Vector2(-7, 0) * scale, c + Vector2(0, -6) * scale, c + Vector2(7, 0) * scale]), mint, 2 * scale, true)


## 2.17 사람 표시: 바라보는 쪽 화살표 + 이름 첫 글자 동그라미. me면 더 크고 흰 바탕에 내 색 테두리.
## dead면 회색에 X. size는 화살표 길이(px)
static func player_mark(ci: CanvasItem, c: Vector2, yaw: float, col: Color, letter: String, size: float, dead: bool = false, me: bool = false) -> void:
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(-fwd.y, fwd.x)
	var fill := Color(0.55, 0.55, 0.55) if dead else (Color(1, 1, 1) if me else col)
	var edge := Color(0.02, 0.03, 0.04, 0.95)
	var tip := c + fwd * size
	var pts := PackedVector2Array([tip, c - fwd * size * 0.55 + right * size * 0.62, c - fwd * size * 0.25, c - fwd * size * 0.55 - right * size * 0.62])
	var out := PackedVector2Array()
	for p in pts:
		out.append(c + (p - c) * 1.28)
	ci.draw_colored_polygon(out, edge)
	if me:
		var ring := PackedVector2Array()
		for p in pts:
			ring.append(c + (p - c) * 1.14)
		ci.draw_colored_polygon(ring, col)
	ci.draw_colored_polygon(pts, fill)
	if letter != "":
		var lc := c - fwd * size * 1.25
		var rad := size * 0.62 + 2.0
		ci.draw_circle(lc, rad + 1.5, edge)
		ci.draw_circle(lc, rad, fill)
		var fs := int(clampf(rad * 1.35, 10.0, 22.0))
		text_center(ci, letter, lc.x, lc.y + fs * 0.36, fs, Color(0.05, 0.05, 0.06), title_font())
	if dead:
		var k := size * 0.5
		ci.draw_line(c - Vector2(k, k), c + Vector2(k, k), Color(0.9, 0.2, 0.2), 2.0, true)
		ci.draw_line(c - Vector2(k, -k), c + Vector2(k, -k), Color(0.9, 0.2, 0.2), 2.0, true)


## 이름의 첫 글자(한글 한 글자나 대문자 하나)
static func initial(name: String) -> String:
	var n := name.strip_edges()
	return n.substr(0, 1).to_upper() if n != "" else "?"
