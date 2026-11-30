# Racine d'une scène de niveau. La carte se peint dans la TileMapLayer « Carte » (une tuile par
# case de 16 px, palette levels/tiles.tres), et dans d'autres TileMapLayer enfants du niveau pour
# poser plusieurs tuiles sur une même case. Les éléments réglables (vent, plateformes mobiles,
# marée…, levels/elements/) sont posés sous « Éléments », les indices sous « Indices ». Au
# lancement, level_data.gd relit chaque scène et en refait une grille de caractères par calque,
# que main.gd sait construire : chaque tuile vaut un caractère de CHARS (voir docs/niveaux.md).
@tool
class_name LevelScene
extends Node2D

const TILE := 16
const COLS := 8  # colonnes de levels/tiles.png
# Caractère de chaque tuile de la palette, dans l'ordre de levels/tiles.png (tools/make_tiles.py).
# Les icônes - L O X | 1 2 a b M W S ~ H Y y _ ( ) 0 ne sont plus des tuiles (elles sont devenues
# des éléments réglables, levels/elements/) : elles restent dans l'image pour ne rien décaler.
const CHARS := "#%=^v<>-" + "LOX|12ab" + "iMWSB~HR" + "PCDEe*Yy" + "_()0pI"
# Source 1 de la palette (levels/murs.png, tools/make_murs.py) : les murs taillés, une rangée par
# style, peints avec les terrains pour que l'éditeur choisisse les bords tout seul
const SHAPED := "rtg"
# Test rapide : lancer la scène du niveau (F6, « Lancer la scène actuelle ») ouvre le jeu
# directement dans ce niveau, sans passer par l'écran titre. Si le niveau contient un nœud
# « DepartTest » (un Marker2D), le fantôme part de là au lieu du départ P. Relu par main.gd.
const TEST_MARKER := "DepartTest"
static var test_path := ""
static var test_start := Vector2.INF  # en px, depuis le coin de la salle
# Dernière rangée de cette source : les pentes (scripts/slopes.gd), raides puis douces
const SLOPE_CHARS := "jkun" + "cdfh" + "lmos"
# Le mur invisible (dernière tuile de levels/tiles.png) : solide mais jamais dessiné en jeu.
# Son icône ne se voit que dans l'éditeur.
const INVISIBLE := "I"

## Nom affiché du niveau. Il sert aussi de clé à la sauvegarde : le changer remet ses records à zéro.
@export var level_name := "":
	set(v):
		level_name = v
		update_configuration_warnings()
## Chapitre du niveau (musique, carte d'ouverture, écran des chapitres). Un nouveau chapitre
## s'ajoute à cette liste dans levels/level.gd.
@export_enum("Le Seuil", "Lumière et ombre", "Profondeurs", "Clocher", "Carillon", "Horloge", "Dernière lueur", "Poursuite", "Regards", "Miroir", "Compagnie", "Le matin") var chapter := "Le Seuil":
	set(v):
		chapter = v
		_preview_changed()
## Face B du chapitre : ouverte par sa sortie secrète, rangée après l'épilogue dans la liste
@export var bside := false
## Face B : la phrase de sa carte d'ouverture
@export var line := ""
## Niveau de l'épilogue (après la vraie fin)
@export var epilogue := false
## Teinte de l'épilogue, de 0 (noir et blanc) à 1 (couleurs)
@export_range(0.0, 1.0, 0.05) var colors := 0.0:
	set(v):
		colors = v
		_preview_changed()
@export_group("Limites")
## Limites de la salle (cadre orange) : la caméra s'y arrête et sous le bas c'est la chute.
## Auto : le plus petit rectangle qui contient toutes les tuiles peintes. Manuelles : le
## rectangle « Limites » du niveau, à déplacer et redimensionner dans la vue 2D (il est créé
## tout seul la première fois, calé sur les limites auto) ; les tuiles hors du cadre restent
## dans le jeu.
@export_enum("Auto", "Manuelles") var bounds := 0:
	set(v):
		bounds = v
		if Engine.is_editor_hint() and is_inside_tree():
			_sync_bounds_node(true)
		_room_changed()
@export_group("Ascension")
## Écrans de la caméra en Ascension, découpés tout seuls depuis le bas quand le niveau n'a aucun
## nœud Ecran (levels/ecran.tscn) : recul de la caméra. 1 : écrans de 30 × 17 cases ; 0,8 : 38 × 21.
## Plus petit = on voit plus loin.
@export_range(0.4, 1.5, 0.05) var screen_zoom := 0.8:
	set(v):
		screen_zoom = v
		_redraw()
@export_group("Aperçu")
## Vue de l'éditeur seulement, rien ne change en jeu. Tuiles : les icônes de la palette.
## Jeu : murs, cristaux, pentes et ponts dessinés comme en jeu, sur le fond du chapitre (les autres
## tuiles gardent leur icône par-dessus). Jeu dans le noir : en plus, la pénombre et la lueur du
## fantôme à son départ, avec les ombres des murs.
@export_enum("Tuiles", "Jeu", "Jeu dans le noir") var apercu := 1:
	set(v):
		apercu = v
		_preview_changed()

const Preview = preload("res://levels/apercu.gd")
var _preview: Preview     # levels/apercu.gd, sous les calques
var _guides: Node2D        # le cadre et les écrans, par-dessus l'aperçu
var _preview_pending := false


func _ready() -> void:
	if Engine.is_editor_hint():
		child_order_changed.connect(_watch_layers)
		_watch_layers()
	elif get_tree().current_scene == self:
		# Scène lancée seule (F6) : on ouvre le jeu sur ce niveau
		test_path = scene_file_path
		var marker := get_node_or_null(TEST_MARKER) as Node2D
		test_start = Vector2.INF
		if marker:
			test_start = _offset_of(marker) - Vector2(_loaded().position) * TILE
		get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")


# Le cadre et les avertissements suivent les calques, même ajoutés après coup
func _watch_layers() -> void:
	if not is_inside_tree():
		return
	_sync_bounds_node()
	for map in _layers():
		if not map.changed.is_connected(_room_changed):
			map.changed.connect(_room_changed)
	_room_changed()


func _room_changed() -> void:
	_redraw()
	update_configuration_warnings()
	_preview_changed()


func _redraw() -> void:
	queue_redraw()
	if _guides:
		_guides.queue_redraw()


# L'aperçu du jeu (levels/apercu.gd) : refait une fois par image au plus, après les changements
func _preview_changed() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree() or _preview_pending:
		return
	_preview_pending = true
	_update_preview.call_deferred()


# L'aperçu et le cadre par-dessus sont des enfants internes, sans propriétaire : jamais enregistrés
func _update_preview() -> void:
	_preview_pending = false
	if not is_inside_tree():
		return
	if apercu == 0:
		for node in [_preview, _guides]:
			if node:
				remove_child(node)
				node.queue_free()
		_preview = null
		_guides = null
		queue_redraw()
		return
	if _preview == null:
		_preview = Preview.new()
		_preview.name = "Apercu"
		_preview.level = self
		add_child(_preview, false, INTERNAL_MODE_FRONT)
	if _guides == null:
		_guides = Node2D.new()
		_guides.name = "Cadre"
		# Ni la pénombre ni les lumières ne l'atteignent
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_guides.material = mat
		_guides.draw.connect(func(): _draw_guides(_guides))
		add_child(_guides, false, INTERNAL_MODE_BACK)
		queue_redraw()
	_preview.rebuild(apercu == 2)
	_guides.queue_redraw()


# Le rectangle « Limites » (levels/limites.gd), enfant direct du niveau, ou null
func _bounds_node() -> LevelBounds:
	for child in get_children():
		if child is LevelBounds:
			return child
	return null


# Dans l'éditeur : en mode Manuelles, crée le rectangle s'il manque (calé sur les limites auto)
# et le montre ; en mode Auto, le cache sans l'effacer, pour le retrouver en revenant en Manuelles.
# Seul le passage en Manuelles le crée : effacé à la main, il ne revient pas tout seul.
func _sync_bounds_node(create := false) -> void:
	var node := _bounds_node()
	if create and bounds == 1 and node == null:
		var rect := _used_rect()
		if rect.size == Vector2i.ZERO:
			rect = Rect2i(0, 0, 30, 17)  # un écran
		node = LevelBounds.new()
		node.name = "Limites"
		node.position = Vector2(rect.position * TILE)
		node.size = Vector2(rect.size * TILE)
		add_child(node)
		move_child(node, 0)  # sous tout le reste : un clic dans la salle sélectionne d'abord le reste
		var root := get_tree().edited_scene_root
		node.owner = root if root and (root == self or root.is_ancestor_of(self)) else self
	if node:
		node.visible = bounds == 1
		if not node.item_rect_changed.is_connected(_room_changed):
			node.item_rect_changed.connect(_room_changed)


const SCREEN := Vector2(480, 270)  # un écran de jeu, en px


# Dans l'éditeur : le contour de la salle et la taille d'un écran (480 × 270) depuis son coin.
# En Ascension (levels/ascension/), la caméra ne défile pas : sans nœud Ecran, on y voit le
# découpage automatique en écrans fixes, comptés depuis le bas comme dans main.gd, avec leur
# numéro (les nœuds Ecran se dessinent eux-mêmes).
func _draw() -> void:
	if not Engine.is_editor_hint() or _guides:
		return
	_draw_guides(self)


# Le dessin de _draw, sur le niveau lui-même ou, avec l'aperçu, sur le nœud par-dessus
func _draw_guides(ci: CanvasItem) -> void:
	var corner := Vector2(_origin()) * TILE
	var size := Vector2(_grid_size()) * TILE
	ci.draw_rect(Rect2(corner, size), Color(1, 0.8, 0.3, 0.9), false, 2.0)
	if not _fixed_screens():
		ci.draw_rect(Rect2(corner, SCREEN), Color(1, 1, 1, 0.25), false, 1.0)
		return
	if not _screens(self).is_empty():
		return
	var line := Color(0.4, 0.9, 1.0, 0.7)
	var bottom := corner.y + size.y
	var screen := SCREEN / screen_zoom
	var font := ThemeDB.fallback_font
	# Limites verticales, si la salle est plus large qu'un écran
	var x := corner.x + screen.x
	while x < corner.x + size.x - 0.5:
		ci.draw_line(Vector2(x, corner.y), Vector2(x, bottom), line, 2.0)
		x += screen.x
	# Limites entre écrans, depuis le bas ; le dernier écran est calé sur le haut de la salle
	var row := 0
	while true:
		var top := bottom - (row + 1) * screen.y
		ci.draw_string(font, Vector2(corner.x + 6, maxf(top, corner.y) + 18), "Écran %d" % (row + 1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, line)
		if top <= corner.y + 0.5:
			break
		ci.draw_line(Vector2(corner.x, top), Vector2(corner.x + size.x, top), line, 2.0)
		row += 1
	# Haut de salle non rond : ce que montre vraiment le dernier écran (il chevauche le précédent)
	if fmod(size.y, screen.y) > 0.5 and size.y > screen.y:
		ci.draw_line(Vector2(corner.x, corner.y + screen.y), Vector2(corner.x + size.x, corner.y + screen.y),
			Color(line, 0.3), 1.0)


func _fixed_screens() -> bool:
	return scene_file_path.contains("/ascension/")


# Les écrans de caméra posés à la main (levels/ecran.gd), où qu'ils soient rangés
func _screens(node: Node) -> Array:
	var out := []
	for c in node.get_children():
		if c is CameraScreen:
			out.append(c)
		elif not c is TileMapLayer:
			out.append_array(_screens(c))
	return out


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if level_name.strip_edges() == "":
		out.append("Donne un nom au niveau (level_name).")
	var layers := _layers()
	if layers.is_empty():
		out.append("Il manque la TileMapLayer « Carte ».")
		return out
	var counts := {}
	var room := _loaded()
	var outside := false
	var moved := false
	for map in layers:
		moved = moved or map.position != Vector2.ZERO
		for cell in map.get_used_cells():
			var c := _char_at(map, cell)
			counts[c] = counts.get(c, 0) + 1
			outside = outside or not room.has_point(cell)
	if outside:
		out.append("Des tuiles sont hors de la salle (cadre orange) : elles seront ignorées.")
	for e in _elements(self):
		if not room.has_point(Vector2i((_offset_of(e) / TILE).round())):
			out.append("L'élément « %s » est hors de la salle (cadre orange)." % e.name)
	if bounds == 1 and _bounds_node() == null:
		out.append("Limites « Manuelles » sans rectangle « Limites » : le jeu les calcule en Auto. Repasse en Auto puis en Manuelles pour le recréer.")
	if moved:
		out.append("Un calque de tuiles a été déplacé : remets sa position à (0, 0), sinon le jeu ne le place pas où on le voit.")
	if counts.get("P", 0) != 1:
		out.append("Il faut exactement un départ (fantôme blanc P).")
	var exits: int = counts.get("E", 0)
	for e in _elements(self):
		if e.element_data().get("type") == "exit":
			exits += 1
	if exits == 0:
		out.append("Il n'y a pas de sortie (tuile E ou élément Sortie).")
	return out


# Les calques de tuiles du niveau : « Carte » et toutes les autres TileMapLayer enfants, dans l'ordre
func _layers() -> Array[TileMapLayer]:
	var out: Array[TileMapLayer] = []
	for child in get_children():
		if child is TileMapLayer:
			out.append(child)
	return out


func _char_at(map: TileMapLayer, cell: Vector2i) -> String:
	var a := map.get_cell_atlas_coords(cell)
	if map.get_cell_source_id(cell) == 1:
		if a.y == SHAPED.length():
			return SLOPE_CHARS[a.x] if a.x >= 0 and a.x < SLOPE_CHARS.length() else "."
		return SHAPED[a.y] if a.y >= 0 and a.y < SHAPED.length() else "."
	var i := a.y * COLS + a.x
	return CHARS[i] if a.x >= 0 and i < CHARS.length() else "."


# Toutes les tuiles peintes, tous calques confondus
func _used_rect() -> Rect2i:
	var rect := Rect2i()
	var first := true
	for map in _layers():
		if map.get_used_cells().is_empty():
			continue
		rect = map.get_used_rect() if first else rect.merge(map.get_used_rect())
		first = false
	return rect


# Coin de la salle, en cases : la tuile la plus en haut à gauche (Auto), ou le coin du rectangle
# « Limites » (Manuelles). On peut peindre partout, même au-dessus ou à gauche de l'origine du
# nœud : la carte est recalée en (0, 0) au lancement
func _origin() -> Vector2i:
	var manual := _manual_rect()
	return manual.position if manual.has_area() else _used_rect().position


# Taille de la salle en cases
func _grid_size() -> Vector2i:
	var manual := _manual_rect()
	if manual.has_area():
		return manual.size
	return _used_rect().size


# Le rectangle « Limites » en cases, ou un rectangle vide en mode Auto (ou s'il manque)
func _manual_rect() -> Rect2i:
	if bounds != 1:
		return Rect2i()
	var node := _bounds_node()
	return node.cells() if node else Rect2i()


# La zone chargée en jeu, en cases : la salle, plus en Manuelles toutes les tuiles peintes autour
# (murs invisibles, décor…). Elles restent dans le jeu même hors du cadre : seules la caméra et la
# chute suivent le cadre.
func _loaded() -> Rect2i:
	var room := Rect2i(_origin(), _grid_size())
	var used := _used_rect()
	if _manual_rect().has_area() and used.has_area():
		return room.merge(used)
	return room


# Le niveau au format de level_data.gd : nom, chapitre, indices [x, y, texte] et un calque de
# carte en texte par TileMapLayer (toutes de la même taille, "." pour une case vide)
func to_data() -> Dictionary:
	var origin := _loaded().position
	var size := _loaded().size
	var layers := []
	for map in _layers():
		var rows := []
		for y in size.y:
			rows.append(".".repeat(size.x))
		for used in map.get_used_cells():
			var cell: Vector2i = used - origin
			if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
				continue
			var row: String = rows[cell.y]
			row[cell.x] = _char_at(map, used)
			rows[cell.y] = row
		layers.append(rows)
	var hints := []
	var holder := get_node_or_null("Indices")
	if holder:
		for h in holder.get_children():
			if h is Node2D and "text" in h:
				var cell := Vector2i((h.position / TILE).floor()) - origin
				hints.append([cell.x, cell.y, h.text])
	# Les éléments réglables : leurs réglages, et leur case depuis le coin de la salle
	var elements := []
	for e in _elements(self):
		var d: Dictionary = e.element_data()
		if d.is_empty():
			continue
		d["cell"] = Vector2i((_offset_of(e) / TILE).round()) - origin
		elements.append(d)
	# Les écrans de caméra de l'Ascension, en px depuis le coin de la salle
	var screens := []
	for s in _screens(self):
		var r: Rect2 = s.rect()
		r.position = _offset_of(s) - Vector2(origin) * TILE
		screens.append(r)
	# Le décor libre (particules, sprites, lumières… posés tels quels dans la scène) : chaque nœud
	# est recopié avec ses enfants, placé depuis le coin de la salle
	var decor := []
	for node in _decor(self):
		decor.append(_pack_decor(node, _offset_of(node) - Vector2(origin) * TILE))
	var data := {"bounds": Rect2(Vector2(_origin() - origin) * TILE, Vector2(_grid_size()) * TILE),
		"name": level_name, "chapter": chapter, "hints": hints, "layers": layers, "elements": elements,
		"screens": screens, "screen_zoom": screen_zoom, "decor": decor}
	if bside:
		data["bside"] = true
		data["line"] = line
	if epilogue:
		data["epilogue"] = true
	if colors > 0.0:
		data["colors"] = colors
	return data


# Tous les éléments réglables de la scène, où qu'ils soient rangés
func _elements(node: Node) -> Array:
	var out := []
	for c in node.get_children():
		if c.has_method("element_data"):
			out.append(c)
		elif not c is TileMapLayer:
			out.append_array(_elements(c))
	return out


# Le décor libre : tous les nœuds visibles que le jeu ne relit pas autrement (CPUParticles2D,
# GPUParticles2D, Sprite2D, PointLight2D, Polygon2D…, ou une scène qu'on y a glissée). Les simples Node2D sans script servent de
# dossiers : on regarde dedans. Les calques, éléments, indices, limites, écrans et le DepartTest
# ne sont pas du décor.
func _decor(node: Node) -> Array:
	var out := []
	for c in node.get_children():
		if c is TileMapLayer or c.has_method("element_data") or c is LevelBounds or c is CameraScreen \
				or c is Marker2D or c.name == "Indices":
			continue
		if c.get_class() in ["Node", "Node2D"] and c.get_script() == null:
			out.append_array(_decor(c))
		elif c is Node2D:
			out.append(c)
	return out


# Une copie du nœud de décor et de ses enfants, prête à poser dans le jeu, à sa place dans la salle
func _pack_decor(node: Node2D, at: Vector2) -> PackedScene:
	var copy: Node2D = node.duplicate(DUPLICATE_SCRIPTS | DUPLICATE_GROUPS)
	copy.scene_file_path = ""
	copy.position = at
	_own(copy, copy)
	var packed := PackedScene.new()
	packed.pack(copy)
	copy.free()
	return packed


func _own(node: Node, root: Node) -> void:
	for c in node.get_children():
		c.owner = root
		_own(c, root)


# Position d'un nœud dans le repère du niveau (sans passer par l'arbre de scène : au lancement,
# le niveau est relu avant d'y être ajouté)
func _offset_of(node: Node2D) -> Vector2:
	var at := node.position
	var p: Node = node.get_parent()
	while p != self and p is Node2D:
		at = (p as Node2D).position + at
		p = p.get_parent()
	return at
