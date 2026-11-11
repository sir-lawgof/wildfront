class_name UiStyle
extends RefCounted
## One place for UI layout numbers, colours and fonts (docs/UI_OVERHAUL.md section 5). Values come from
## data/ui.json; screens and HUD panels read them here instead of hard-coding sizes.

const PATH := "res://data/ui.json"

static var _d: Dictionary = {}
static var _fonts: Dictionary = {}
## Player settings applied by main.gd / Options.
static var text_scale: float = 1.0
static var clean_font: bool = true
static var colorblind: bool = false
static var reduce_motion: bool = false
## Physical pixels per logical pixel (window stretch x UI scale), set by UiSettings.apply.
static var display_scale: float = 1.0
## Smallest text, in physical pixels, at any resolution and UI scale.
const MIN_PHYSICAL_PX := 11.0


static func data() -> Dictionary:
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_d = j if j is Dictionary else {"colors": {}}
	return _d


## Colour by name ("gold", "chat_team", "melee"...).
static func c(name: String, fallback: Color = Color.WHITE) -> Color:
	var h := str((data().get("colors", {}) as Dictionary).get(name, ""))
	return Color.html(h) if h != "" else fallback


static func hex(name: String) -> String:
	return c(name).to_html(false)


## A number from a section, e.g. n("minimap", "diameter").
static func n(section: String, key: String, fallback: float = 0.0) -> float:
	return float((data().get(section, {}) as Dictionary).get(key, fallback))


static func v2(section: String, key: String, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	var a = (data().get(section, {}) as Dictionary).get(key, null)
	if a is Array and (a as Array).size() >= 2:
		return Vector2(float(a[0]), float(a[1]))
	return fallback


static func num(key: String, fallback: float = 0.0) -> float:
	return float(data().get(key, fallback))


## Font size with the player's text-size setting applied. Pixel text never goes below its readable minimum.
static func fs(size: int) -> int:
	var s := int(round(size * text_scale))
	if not clean_font:
		s = maxi(s, int(n("font", "min_pixel_size", 14)))
	# Never smaller than ~11 px on screen (small windows at 75% UI scale).
	return maxi(s, int(ceil(MIN_PHYSICAL_PX / maxf(display_scale, 0.1))))


## The UI font: the open-licence pixel font, or Godot's clean default when "Clean font" is on.
static func font() -> Font:
	if clean_font:
		return clean()
	if not _fonts.has("pixel"):
		var path := str((data().get("font", {}) as Dictionary).get("pixel", ""))
		var f: Font = null
		if path != "" and ResourceLoader.exists(path):
			f = load(path) as Font
		if f == null and path != "" and FileAccess.file_exists(path):
			var ff := FontFile.new()
			ff.data = FileAccess.get_file_as_bytes(path)
			f = ff
		if f is FontFile:
			(f as FontFile).antialiasing = TextServer.FONT_ANTIALIASING_NONE
			(f as FontFile).hinting = TextServer.HINTING_NONE
			(f as FontFile).subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_fonts["pixel"] = f if f != null else clean()
	return _fonts["pixel"]


## A real text label for HUD overlays (counts, orb values, hitsplats, names): the UI font with a black outline,
## ignoring the mouse. Every in-game text is a Label/RichTextLabel node, never painted with draw_string, so it
## follows the font, text-size and clean-font settings and stays sharp at every UI scale.
static func overlay_label(size: int, color: Color = Color.WHITE, outline: int = 3, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", outline * 2)
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


## Clean fallback font for long text and tooltips when the pixel font is hard to read.
static func clean() -> Font:
	return ThemeDB.fallback_font


static func ally() -> Color:
	return c("ally_cb") if colorblind else c("ally")


static func enemy() -> Color:
	return c("enemy_cb") if colorblind else c("enemy")


static func style_color(style: String) -> Color:
	return c(style, c("cream"))


## Icon name for a combat style (one icon per concept across the whole UI).
static func style_icon(style: String) -> String:
	return "style_" + (style if ["melee", "ranged", "magic"].has(style) else "combat")
