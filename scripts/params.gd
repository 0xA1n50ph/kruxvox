extends RefCounted
## Esquemas de parâmetros: descrevem cada ajuste (tipo, faixa, padrão e como sortear).
## A interface (ui/control_panel.gd) e o RANDOM (randomizer.gd) são gerados a partir deles.
##
## Campos de uma entrada:
##   id, label, type ("float" | "int" | "bool" | "enum" | "color"), default
##   min, max            faixa da interface (float/int)
##   rmin, rmax          faixa usada pelo random (padrão = min/max)
##   options             nomes das opções (enum)
##   p_default           chance do random manter o valor padrão (efeito "desligado")
##   p_true              chance de true no random (bool)
##   dark                cor sorteada escura (fundos)
##   no_random           nunca sorteado


static func f(id: String, label: String, mn: float, mx: float, def: float, extra := {}) -> Dictionary:
	var d := {"id": id, "label": label, "type": "float", "min": mn, "max": mx, "default": def}
	d.merge(extra, true)
	return d


static func i(id: String, label: String, mn: int, mx: int, def: int, extra := {}) -> Dictionary:
	var d := {"id": id, "label": label, "type": "int", "min": mn, "max": mx, "default": def}
	d.merge(extra, true)
	return d


static func b(id: String, label: String, def: bool, extra := {}) -> Dictionary:
	var d := {"id": id, "label": label, "type": "bool", "default": def}
	d.merge(extra, true)
	return d


static func e(id: String, label: String, options: Array, def: int, extra := {}) -> Dictionary:
	var d := {"id": id, "label": label, "type": "enum", "options": options, "default": def}
	d.merge(extra, true)
	return d


static func c(id: String, label: String, def: Color, extra := {}) -> Dictionary:
	var d := {"id": id, "label": label, "type": "color", "default": def}
	d.merge(extra, true)
	return d


static func defaults(schema: Array) -> Dictionary:
	var d := {}
	for p: Dictionary in schema:
		d[p.id] = p.default
	return d


## Garante que `values` tenha todas as chaves do esquema (sem trocar o objeto).
static func fill_missing(schema: Array, values: Dictionary) -> void:
	for p: Dictionary in schema:
		if not values.has(p.id):
			values[p.id] = p.default


## Converte valores vindos de JSON (números sempre float) para o tipo do esquema.
static func coerce(schema: Array, values: Dictionary) -> void:
	for p: Dictionary in schema:
		if not values.has(p.id):
			continue
		var v: Variant = values[p.id]
		match p.type:
			"float":
				values[p.id] = float(v)
			"int", "enum":
				values[p.id] = int(v)
			"bool":
				values[p.id] = bool(v)
			"color":
				if v is String:
					values[p.id] = Color.html(v)


static func reset(schema: Array, values: Dictionary) -> void:
	for p: Dictionary in schema:
		values[p.id] = p.default


static func random_value(p: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if p.has("p_default") and rng.randf() < p.p_default:
		return p.default
	match p.type:
		"float":
			return rng.randf_range(p.get("rmin", p.min), p.get("rmax", p.max))
		"int":
			return rng.randi_range(int(p.get("rmin", p.min)), int(p.get("rmax", p.max)))
		"bool":
			return rng.randf() < p.get("p_true", 0.5)
		"enum":
			return rng.randi_range(0, p.options.size() - 1)
		"color":
			if p.get("dark", false):
				return Color.from_hsv(rng.randf(), rng.randf_range(0.3, 1.0), rng.randf_range(0.0, 0.1))
			return Color.from_hsv(rng.randf(), rng.randf_range(0.5, 1.0), rng.randf_range(0.7, 1.0))
	return p.default


static func randomize_into(schema: Array, values: Dictionary, rng: RandomNumberGenerator) -> void:
	for p: Dictionary in schema:
		if not p.get("no_random", false):
			values[p.id] = random_value(p, rng)


## Pequena variação em torno dos valores atuais ("Mutar").
static func mutate_into(schema: Array, values: Dictionary, rng: RandomNumberGenerator, amount := 0.12) -> void:
	for p: Dictionary in schema:
		if p.get("no_random", false):
			continue
		var v: Variant = values.get(p.id, p.default)
		match p.type:
			"float":
				values[p.id] = clampf(v + rng.randf_range(-1.0, 1.0) * (p.max - p.min) * amount, p.min, p.max)
			"int":
				if rng.randf() < amount * 2.0:
					values[p.id] = clampi(int(v) + rng.randi_range(-1, 1), int(p.min), int(p.max))
			"bool":
				if rng.randf() < amount * 0.5:
					values[p.id] = not v
			"enum":
				if rng.randf() < amount * 0.5:
					values[p.id] = rng.randi_range(0, p.options.size() - 1)
			"color":
				var col: Color = v
				values[p.id] = Color.from_hsv(fposmod(col.h + rng.randf_range(-amount, amount), 1.0), col.s, col.v)
