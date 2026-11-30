# Lucioles en jeu (élément levels/elements/lucioles.gd) : chacune erre dans la zone sur une
# trajectoire faite de quelques sinus lents (un vol hésitant, jamais en ligne droite), revient
# doucement quand elle s'en écarte, fuit un peu le fantôme, et clignote à son propre rythme.
# Dessinées sans ombrage et en mode additif : elles brillent même dans le noir du niveau.
extends Node2D

const Glow = preload("res://scripts/glow.gd")

var rect: Rect2
var count := 8
var color := Color(0.85, 1.0, 0.45)
var glow := 1.0
var speed := 1.0
var blink := 0.8
var lights := false
var player: Node2D

var flies := []  # un dictionnaire par luciole
var halo: Texture2D
var t := 0.0


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	halo = _halo_texture()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in count:
		var f := {
			"pos": rect.position + Vector2(rng.randf(), rng.randf()) * rect.size,
			"vel": Vector2.ZERO,
			# Trois fréquences et phases par axe : un vol qui change sans cesse d'idée
			"fx": Vector3(rng.randf_range(0.2, 0.5), rng.randf_range(0.6, 1.1), rng.randf_range(1.3, 2.1)),
			"fy": Vector3(rng.randf_range(0.2, 0.5), rng.randf_range(0.6, 1.1), rng.randf_range(1.3, 2.1)),
			"px": Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU),
			"py": Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU),
			# Clignotement : une période, et l'instant où elle en est
			"period": rng.randf_range(2.0, 5.0),
			"phase": rng.randf(),
			"size": rng.randf_range(0.8, 1.2),
			"light": null,
		}
		if lights:
			var l := PointLight2D.new()
			l.texture = Glow.make_light_texture()
			l.texture_scale = 0.18 * glow
			l.color = color
			l.energy = 0.0
			add_child(l)
			f["light"] = l
		flies.append(f)


func _process(delta: float) -> void:
	t += delta
	var away := Vector2.INF
	if player and is_instance_valid(player):
		away = player.global_position - global_position
	for f in flies:
		var fx: Vector3 = f["fx"]
		var fy: Vector3 = f["fy"]
		var px: Vector3 = f["px"]
		var py: Vector3 = f["py"]
		var ts := t * speed
		# L'envie de voler : somme de sinus lents, pondérés (le plus lent domine)
		var wish := Vector2(
			sin(ts * fx.x + px.x) + 0.6 * sin(ts * fx.y + px.y) + 0.35 * sin(ts * fx.z + px.z),
			sin(ts * fy.x + py.x) + 0.6 * sin(ts * fy.y + py.y) + 0.35 * sin(ts * fy.z + py.z))
		var target: Vector2 = wish * 9.0 * speed
		var pos: Vector2 = f["pos"]
		# Hors de la zone, elle y revient sans à-coup
		var inside := rect.grow(-4.0)
		var back := Vector2(
			inside.position.x - pos.x if pos.x < inside.position.x else (inside.end.x - pos.x if pos.x > inside.end.x else 0.0),
			inside.position.y - pos.y if pos.y < inside.position.y else (inside.end.y - pos.y if pos.y > inside.end.y else 0.0))
		target += back * 2.0
		# Le fantôme approche : elle s'écarte
		if away != Vector2.INF:
			var d: Vector2 = pos - away
			var dist := d.length()
			if dist < 28.0 and dist > 0.01:
				target += d / dist * (28.0 - dist) * 1.5
		var vel: Vector2 = f["vel"]
		vel = vel.lerp(target, 1.0 - exp(-1.5 * delta))
		f["vel"] = vel
		f["pos"] = pos + vel * delta
		f["phase"] = fmod(f["phase"] + delta / f["period"], 1.0)
		var l: PointLight2D = f["light"]
		if l:
			l.position = f["pos"]
			l.energy = 0.8 * _brightness(f["phase"])
	queue_redraw()


# Éclat d'une luciole au fil de son cycle : une montée douce, un éclat, puis un long repos à
# peine visible. Sans clignotement, elle reste allumée.
func _brightness(phase: float) -> float:
	var pulse := 0.0
	if phase < 0.35:
		var k := phase / 0.35
		pulse = sin(k * PI)
		pulse *= pulse
	return lerpf(1.0, 0.08 + 0.92 * pulse, blink)


func _draw() -> void:
	for f in flies:
		var b := _brightness(f["phase"])
		var r: float = 9.0 * glow * f["size"]
		var c := Color(color, 0.7 * b)
		draw_texture_rect(halo, Rect2(f["pos"] - Vector2(r, r), Vector2(r, r) * 2.0), false, c)
		draw_circle(f["pos"], 0.9, Color(color.lerp(Color.WHITE, 0.6), b))


# Un halo rond et doux, opaque au centre et qui s'éteint vers le bord
func _halo_texture() -> Texture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.2, Color(1, 1, 1, 0.6))
	grad.add_point(0.5, Color(1, 1, 1, 0.15))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	return tex
