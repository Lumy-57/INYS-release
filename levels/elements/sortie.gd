# Sortie : la faille de lumière qui finit le niveau, comme la tuile E, mais réglable. Debout, elle
# se pose sur le sol (dans la case juste au-dessus), monte sur « Largeur » cases et on y entre par
# le côté ; couchée, elle
# s'étend à l'horizontale sur « Largeur » cases, par exemple dans un trou du plafond pour une
# sortie vers le haut (ou dans le sol, pour une sortie vers le bas).
@tool
extends LevelElement

## Debout (on y entre par le côté) ou couchée (on y entre par en haut ou par en bas)
@export_enum("Debout", "Couchée") var orientation := 1
## Taille de la faille, en cases : couchée, elle part de la case du nœud vers la droite ;
## debout, elle monte depuis le sol de la case du nœud
@export_range(1, 8, 1) var largeur := 2


func element_data() -> Dictionary:
	return {"type": "exit", "flat": orientation == 1, "width": largeur}


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	if orientation == 1:
		var w := largeur * TILE
		draw_rect(Rect2(1, 4, w - 2, 8), Color(1, 1, 1, 0.3))
		draw_rect(Rect2(1, 7, w - 2, 2), Color.WHITE)
		_note(Vector2(2, -3), "sortie")
	else:
		var h := largeur * TILE - 2
		draw_rect(Rect2(4, TILE - h, 8, h), Color(1, 1, 1, 0.3))
		draw_rect(Rect2(7, TILE - h, 2, h), Color.WHITE)
		_note(Vector2(2, TILE - h - 3), "sortie")
