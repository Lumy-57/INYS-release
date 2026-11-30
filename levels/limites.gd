# Les limites d'un niveau réglées à la main : réglage « Bounds » du nœud Niveau sur « Manuelles ».
# Le nœud Niveau crée ce rectangle tout seul (nommé « Limites », enfant direct du niveau) ; on le
# déplace et on le redimensionne dans la vue 2D avec ses poignées, ou dans l'Inspecteur
# (Layout > Transform : Position et Size, en px). Il se cale tout seul sur la grille des cases
# (16 px) et ne se voit pas en jeu. Relu par levels/level.gd (_origin, _grid_size).
@tool
class_name LevelBounds
extends ReferenceRect

const TILE := 16
const INK := Color(1, 0.8, 0.3, 0.9)


func _init() -> void:
	editor_only = true
	border_color = INK
	border_width = 2.0
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	if Engine.is_editor_hint():
		item_rect_changed.connect(_snap)
		_snap()


# Coin et taille sur la grille, au moins une case
func _snap() -> void:
	var at := (position / TILE).round() * TILE
	var big := ((size / TILE).round() * TILE).max(Vector2(TILE, TILE))
	if at != position:
		position = at
	if big != size:
		size = big
	queue_redraw()


# Le rectangle en cases, dans le repère du niveau
func cells() -> Rect2i:
	var at := Vector2i((position / TILE).round())
	var big := Vector2i((size / TILE).round()).max(Vector2i.ONE)
	return Rect2i(at, big)


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var r := cells()
	draw_string(ThemeDB.fallback_font, Vector2(6, -6), "Limites  %d × %d cases" % [r.size.x, r.size.y],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
