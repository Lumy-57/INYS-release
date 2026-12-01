# Bloc de sablier : chaque sablier (tuile B) qu'on touche se retourne et inverse tous les blocs de
# sablier du niveau. L'état est mémorisé à chaque bougie.
@tool
extends LevelElement

## Taille du bloc, en cases
@export var size := Vector2i(3, 1)
## Solide au repos (avant le premier sablier), ou solide une fois les sabliers retournés
@export_enum("Solide au repos", "Solide une fois retourné") var etat := 0


func element_data() -> Dictionary:
	return {"type": "chime", "size": size, "kind": "ab"[etat]}


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var r := _zone(size)
	if etat == 0:
		draw_rect(r, Color(0.7, 0.7, 0.7))
		draw_rect(r, Color(0.95, 0.95, 0.95), false, 1.0)
	else:
		draw_rect(r, Color(0.7, 0.7, 0.7, 0.15))
		_dotted(r, INK)
	# Un petit sablier par case : sable en bas au repos, en haut une fois retourné
	var ink := Color(0.2, 0.2, 0.2) if etat == 0 else INK
	var sd := 1.0 if etat == 0 else -1.0
	for y in size.y:
		for x in size.x:
			var c := Vector2(x, y) * TILE + Vector2(8, 8)
			draw_line(c + Vector2(-4, -4.5), c + Vector2(4, -4.5), ink, 1.0)
			draw_line(c + Vector2(-4, 4.5), c + Vector2(4, 4.5), ink, 1.0)
			draw_polyline(PackedVector2Array([c + Vector2(-3, -4), c + Vector2(3, -4), c + Vector2(0.5, 0), c + Vector2(3, 4),
				c + Vector2(-3, 4), c + Vector2(-0.5, 0), c + Vector2(-3, -4)]), ink, 1.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-2.5, 4 * sd), c + Vector2(2.5, 4 * sd), c + Vector2(0, 1.5 * sd)]), ink)
	_note(Vector2(2, -3), "au repos" if etat == 0 else "retourné")
