# Sablier (tuile B) : quand le fantôme le touche, il se retourne et inverse les blocs de sablier
# ("a" et "b", éléments BlocCarillon). Tous les sabliers du niveau se retournent ensemble ; le sable
# repart alors du haut et s'écoule (pour le décor : les blocs, eux, restent comme ils sont).
# Il se réarme quand le fantôme en est sorti et s'est posé (ou après un court délai) :
# traverser un sablier en montant puis en redescendant ne le retourne qu'une fois.
extends Area2D

signal rung(glass)

const REARM_TIME := 0.8
const FLIP_TIME := 0.28  # durée du demi-tour
const RUN_TIME := 2.4    # le sable met ce temps à passer d'un bulbe à l'autre (pour le décor)

var player: CharacterBody2D
var armed := true
var since := 0.0
var top := 0.0       # part du sable dans le bulbe du haut (0 à 1)
var flipping := -1.0  # avancée du demi-tour (0 à 1), ou -1
var t := 0.0
var light: PointLight2D


func _ready() -> void:
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 14)
	cs.shape = rect
	add_child(cs)
	light = PointLight2D.new()
	light.texture = preload("res://scripts/glow.gd").make_light_texture()
	light.texture_scale = 0.3
	light.energy = 0.35
	light.color = Color(1.0, 0.9, 0.7)
	add_child(light)
	body_entered.connect(_on_enter)


func _on_enter(body) -> void:
	if body != player or player.Dead or not armed:
		return
	armed = false
	since = 0.0
	rung.emit(self)


func _physics_process(delta: float) -> void:
	if armed:
		return
	since += delta
	if not overlaps_body(player) and (player.is_on_floor() or since >= REARM_TIME or player.Dead):
		armed = true


# Tous les sabliers du niveau se retournent ensemble quand l'un d'eux est touché
func flip() -> void:
	if flipping >= 0.0:
		_end_flip()
	flipping = 0.0
	light.energy = 1.2


# Après une mort : posé, le sable au fond, sans animation
func reset() -> void:
	flipping = -1.0
	rotation = 0.0
	top = 0.0
	armed = true


func _end_flip() -> void:
	flipping = -1.0
	rotation = 0.0
	# Retourné, le bulbe du bas est devenu celui du haut
	top = 1.0 - top


func _process(delta: float) -> void:
	t += delta
	light.energy = lerpf(light.energy, 0.35, 1.0 - exp(-4.0 * delta))
	if flipping >= 0.0:
		flipping += delta / FLIP_TIME
		var u := minf(flipping, 1.0)
		rotation = PI * (u * u * (3.0 - 2.0 * u))
		if flipping >= 1.0:
			_end_flip()
	else:
		top = maxf(top - delta / RUN_TIME, 0.0)
	queue_redraw()


func _draw() -> void:
	# Origine au centre de la tuile
	var frame := Color(0.85, 0.7, 0.45)
	var glass := Color(0.9, 0.95, 1.0, 0.55)
	var sand := Color(1.0, 0.82, 0.45)
	# Montants et socles
	draw_rect(Rect2(-6, -7, 12, 2), frame)
	draw_rect(Rect2(-6, 5, 12, 2), frame)
	draw_line(Vector2(-5.5, -5), Vector2(-5.5, 5), frame, 1.0)
	draw_line(Vector2(5.5, -5), Vector2(5.5, 5), frame, 1.0)
	# Les deux bulbes de verre
	var up := PackedVector2Array([Vector2(-4, -5), Vector2(4, -5), Vector2(0.6, 0), Vector2(-0.6, 0)])
	var down := PackedVector2Array([Vector2(-0.6, 0), Vector2(0.6, 0), Vector2(4, 5), Vector2(-4, 5)])
	draw_polyline(up + PackedVector2Array([up[0]]), glass, 1.0)
	draw_polyline(down + PackedVector2Array([down[0]]), glass, 1.0)
	# Le sable : un triangle en haut (qui se vide par le bas), un tas en bas (qui monte)
	var a := clampf(top, 0.0, 1.0)
	if a > 0.02:
		var h := 4.5 * sqrt(a)
		draw_colored_polygon(PackedVector2Array([Vector2(-h * 0.8, -h), Vector2(h * 0.8, -h), Vector2(0, 0)]), sand)
		if flipping < 0.0:
			draw_line(Vector2(0, 0), Vector2(0, 4.5), sand, 1.0)
	var b := 1.0 - a
	if b > 0.02:
		var hb := 4.0 * sqrt(b)
		draw_colored_polygon(PackedVector2Array([Vector2(-4, 4.8), Vector2(4, 4.8), Vector2(hb * 0.4, 4.8 - hb), Vector2(-hb * 0.4, 4.8 - hb)]), sand)
