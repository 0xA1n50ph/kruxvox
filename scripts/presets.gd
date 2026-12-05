extends RefCounted
## Cenas prontas (teclas 1-9), salvar/carregar receitas em user://presets e JSON.
## Uma receita é um estado parcial: {layers: {id: {...}}, camera, post, env, palette}.
## Ao aplicar, o que não está na receita volta ao padrão.

const DIR := "user://presets"


static func builtin() -> Array:
	return [
		{"name": "Orbe", "recipe": {
			"layers": {"orb": {"enabled": true}},
			"camera": {"mode": 0, "distance": 13.0, "height": 3.5, "sway": 3.0},
			"post": {"feedback": 0.55, "fb_zoom": 1.01, "zoom_bass": 0.02},
		}},
		{"name": "Túnel Osc", "recipe": {
			"layers": {"tunnel": {"enabled": true}},
			"camera": {"mode": 2, "fov": 75.0, "fov_kick": 12.0, "roll": 0.4, "sway": 2.0, "shake": 0.0},
			"post": {"feedback": 0.5, "fb_zoom": 1.025, "zoom_bass": 0.04, "modulate": 0.25, "modulate_high": 0.8, "chroma": 0.002},
		}},
		{"name": "Grade", "recipe": {
			"layers": {"grid": {"enabled": true}},
			"camera": {"mode": 0, "distance": 20.0, "height": 11.0, "target_y": 1.0, "fov": 55.0, "fov_kick": 6.0, "bass_push": 3.0, "sway": 4.0, "speed": 0.7},
			"post": {"feedback": 0.5, "fb_rotate": 0.004, "fb_zoom": 0.995, "fb_hue": 0.02, "kaleid": 4, "kaleid_speed": 0.05, "chroma": 0.0015},
		}},
		{"name": "Formas", "recipe": {
			"layers": {"shapes": {"enabled": true}},
			"camera": {"mode": 1, "distance": 15.0, "height": 0.0, "sway": 2.0, "fov_kick": 0.0, "bass_push": 1.5, "shake": 0.0},
			"post": {"feedback": 0.85, "fb_zoom": 0.985, "zoom_bass": -0.02, "fb_rotate": 0.012, "fb_hue": 0.03, "fb_modulate": 0.4, "kaleid": 6, "kaleid_speed": 0.15, "modulate": 0.1, "modulate_high": 0.6},
		}},
		{"name": "Espectrograma", "recipe": {
			"layers": {"terrain": {"enabled": true}},
			"camera": {"mode": 1, "distance": 34.0, "height": 25.0, "target_y": 1.0, "sway": 4.0, "speed": 0.5, "fov": 65.0, "fov_kick": 6.0, "bass_push": 0.0, "shake": 0.0},
			"post": {"feedback": 0.45, "fb_zoom": 1.004, "chroma": 0.0025, "zoom_bass": 0.01},
		}},
		{"name": "Raymarch", "recipe": {
			"layers": {"raymarch": {"enabled": true, "corridor": true}},
			"camera": {"mode": 2, "fov": 70.0, "fov_kick": 10.0, "roll": 0.2, "sway": 2.0, "shake": 0.0},
			"post": {"feedback": 0.5, "fb_zoom": 1.015, "zoom_bass": 0.03, "fb_hue": 0.04, "modulate": 0.12, "modulate_high": 0.5, "chroma": 0.003},
		}},
		{"name": "Galáxia", "recipe": {
			"layers": {
				"inst_a": {"enabled": true, "prim": 1, "pattern": 2, "count": 2500, "radius": 14.0, "twist": 3.0, "size": 0.12, "size_react": 2.0, "band_map": 3, "jitter": 0.15, "appear_at": 0.3},
				"orb": {"enabled": true, "bars": false, "shards": false, "blob_size": 0.7, "bursts": true},
			},
			"camera": {"mode": 3, "distance": 22.0, "speed": 0.6, "height": 0.0},
			"post": {"feedback": 0.75, "fb_rotate": 0.006, "fb_hue": 0.03},
		}},
		{"name": "Catedral", "recipe": {
			"layers": {
				"raymarch": {"enabled": true, "corridor": false, "clear_radius": 16.0, "shape_mode": 4, "cell": 6.0, "appear_at": 0.35},
				"shapes": {"enabled": true, "orient": 1, "count": 14, "step": 0.6},
			},
			"camera": {"mode": 0, "distance": 12.0, "height": 2.0},
			"post": {"feedback": 0.6, "chroma": 0.003, "fb_zoom": 1.01},
		}},
		{"name": "DNA", "recipe": {
			"layers": {
				"inst_a": {"enabled": true, "prim": 3, "pattern": 4, "count": 600, "radius": 10.0, "twist": 4.0, "size": 0.35, "stretch": 2.0, "appear_at": 0.25},
				"inst_b": {"enabled": true, "prim": 7, "pattern": 6, "count": 300, "radius": 20.0, "size": 0.3, "spin_speed": 0.5, "appear_at": 0.5},
				"grid": {"enabled": true, "offset_y": -8.0, "height": 3.0},
			},
			"camera": {"mode": 4, "distance": 16.0},
			"post": {"feedback": 0.65, "mirror": 1, "fb_hue": 0.02},
		}},
	]


# --- JSON ----------------------------------------------------------------------

static func to_json(state: Dictionary) -> String:
	return JSON.stringify(_encode(state), "  ")


static func from_json(text: String) -> Dictionary:
	var data = JSON.parse_string(text)
	return data if data is Dictionary else {}


static func _encode(v: Variant) -> Variant:
	if v is Color:
		return "#" + (v as Color).to_html(false)
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = _encode(v[k])
		return out
	if v is Array:
		var arr := []
		for item in v:
			arr.append(_encode(item))
		return arr
	return v


# --- Arquivos ------------------------------------------------------------------

static func _safe_name(name: String) -> String:
	return name.strip_edges().validate_filename()


static func list_saved() -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(DIR):
		return out
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".json"):
			out.append(f.get_basename())
	out.sort()
	return out


static func save(name: String, state: Dictionary) -> bool:
	var safe := _safe_name(name)
	if safe == "":
		return false
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := FileAccess.open("%s/%s.json" % [DIR, safe], FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(to_json(state))
	return true


static func load_saved(name: String) -> Dictionary:
	var path := "%s/%s.json" % [DIR, _safe_name(name)]
	if not FileAccess.file_exists(path):
		return {}
	return from_json(FileAccess.get_file_as_string(path))


static func delete(name: String) -> void:
	DirAccess.remove_absolute("%s/%s.json" % [DIR, _safe_name(name)])
