class_name UiArt
extends RefCounted
## Loads the generated UI art (assets/ui/, made by art/ui/make_ui_atlas.py) by name from assets/ui/atlas.json.
## The PNG on disk is read first, so a repainted file shows up with no code change and no re-import; an
## exported build falls back to the imported texture. Missing art returns null and callers draw a fallback.

const DIR := "res://assets/ui/"

static var _atlas: Dictionary = {}
static var _tex: Dictionary = {}
static var _boxes: Dictionary = {}
## Textures from before a reload stay referenced: controls that drew them keep valid draw commands until
## they next redraw (a freed texture would draw as a white box).
static var _retired: Array = []


static func atlas() -> Dictionary:
	if _atlas.is_empty():
		var p := DIR + "atlas.json"
		var j = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
		_atlas = j if j is Dictionary else {"frames": {}, "icons": {}, "sprites": {}}
	return _atlas


## Clears caches (Options "Reload UI art", tests).
static func reload() -> void:
	_atlas = {}
	_retired.append_array(_tex.values())
	_retired.append_array(_boxes.values())
	_tex.clear()
	_boxes.clear()


static func _entry(name: String) -> Dictionary:
	var a := atlas()
	for group in ["icons", "frames", "sprites"]:
		var g: Dictionary = a.get(group, {})
		if g.has(name):
			return g[name]
	return {}


static func has(name: String) -> bool:
	return not _entry(name).is_empty()


static func _load_png(rel: String) -> Texture2D:
	var res_path := DIR + rel
	var abs_path := ProjectSettings.globalize_path(res_path)
	if abs_path != "" and FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	return null


## Texture for any named sprite, icon or frame; null if it doesn't exist.
static func tex(name: String) -> Texture2D:
	if _tex.has(name):
		return _tex[name]
	var e := _entry(name)
	var t: Texture2D = null
	if not e.is_empty():
		t = _load_png(str(e["file"]))
	_tex[name] = t
	return t


static func icon(name: String) -> Texture2D:
	return tex(name)


static func margins(name: String) -> Array:
	var e := _entry(name)
	return e.get("margins", [6, 6, 6, 6])


## A 9-slice StyleBoxTexture for a frame. pad adds content padding on top of the border margins.
static func box(name: String, pad: float = 2.0, tint: Color = Color.WHITE) -> StyleBox:
	var key := "%s:%s:%s" % [name, pad, tint]
	if _boxes.has(key):
		return _boxes[key]
	var t := tex(name)
	var sb: StyleBox
	if t == null:
		var f := StyleBoxFlat.new()
		f.bg_color = Color("3e3529")
		f.border_color = Color("1a160f")
		f.set_border_width_all(2)
		f.set_content_margin_all(6 + pad)
		sb = f
	else:
		var s := StyleBoxTexture.new()
		s.texture = t
		var m := margins(name)
		s.texture_margin_left = float(m[0])
		s.texture_margin_top = float(m[1])
		s.texture_margin_right = float(m[2])
		s.texture_margin_bottom = float(m[3])
		s.content_margin_left = float(m[0]) * 0.6 + pad
		s.content_margin_top = float(m[1]) * 0.6 + pad
		s.content_margin_right = float(m[2]) * 0.6 + pad
		s.content_margin_bottom = float(m[3]) * 0.6 + pad
		s.modulate_color = tint
		sb = s
	_boxes[key] = sb
	return sb
