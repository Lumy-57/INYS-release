# Aperçu du jeu dans l'éditeur : sous les tuiles d'un niveau, les murs, cristaux, pentes et ponts
# sont dessinés comme en jeu (scripts/tiles_drawer.gd), sur le fond noir et le décor du chapitre
# (scripts/backdrop.gd). Les icônes de ces tuiles-là sont masquées ; celles qui n'ont pas de dessin
# propre (départ, bougies, sorties, étincelles…) restent visibles par-dessus.
# Créé par levels/level.gd, seulement dans l'éditeur, comme enfant interne du niveau : il n'est
# jamais enregistré dans la scène et ne change rien au niveau. Réglage « Aperçu » du niveau.
@tool
extends Node2D

const TilesDrawer = preload("res://scripts/tiles_drawer.gd")
const Backdrop = preload("res://scripts/backdrop.gd")
const Palette = preload("res://scripts/palette.gd")
const Slopes = preload("res://scripts/slopes.gd")
const Glow = preload("res://scripts/glow.gd")

const TILE := 16
const RIM := 4.0  # comme dans main.gd : retrait des ombres sous le liseré
# Mêmes listes que main.gd
const SOLID_CHARS := ["#", "=", "r", "t", "g", "I"]
const SEEN_SOLID_CHARS := ["#", "=", "r", "t", "g"]
# Tuiles de levels/tiles.png que l'aperçu dessine lui-même : leur icône est cachée
const DRAWN := "#%^v<>p"
const TILES_GRID := Vector2(8, 5)   # levels/tiles.png, en tuiles
const MURS_GRID := Vector2(16, 4)   # levels/murs.png : murs taillés et pentes, toujours dessinés

# Cache les icônes dessinées par l'aperçu. Posé directement sur le rendu des calques (sans
# toucher à leur propriété material) : rien n'est enregistré dans la scène. Chaque atlas se
# reconnaît à ses proportions (Godot peut ajouter une marge autour de chaque tuile).
const SHADER := """
shader_type canvas_item;
uniform float hidden[40];
uniform vec2 tiles_grid;
uniform vec2 murs_grid;
void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	float ratio = size.x / size.y;
	if (abs(ratio - murs_grid.x / murs_grid.y) < 0.01) {
		discard;
	}
	if (abs(ratio - tiles_grid.x / tiles_grid.y) < 0.01) {
		ivec2 cell = ivec2(floor(UV * tiles_grid));
		int i = cell.y * int(tiles_grid.x) + cell.x;
		if (i >= 0 && i < 40 && hidden[i] > 0.5) {
			discard;
		}
	}
}
"""

var level  # le niveau (levels/level.gd)
var _material: ShaderMaterial
var _masked: Array[TileMapLayer] = []
var _built := false


func _init() -> void:
	z_index = 0
	var shader := Shader.new()
	shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("tiles_grid", TILES_GRID)
	_material.set_shader_parameter("murs_grid", MURS_GRID)


# Quand l'éditeur change d'onglet, la scène sort de l'arbre puis y revient : on remasque
func _enter_tree() -> void:
	if _built and level:
		level._preview_changed()


func _exit_tree() -> void:
	_unmask()


# Rend les icônes à tous les calques masqués
func _unmask() -> void:
	for map in _masked:
		if is_instance_valid(map):
			var own: Material = map.material
			RenderingServer.canvas_item_set_material(map.get_canvas_item(), own.get_rid() if own else RID())
	_masked.clear()


# Refait tout l'aperçu d'après les calques du niveau
func rebuild(dark: bool) -> void:
	_built = true
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_unmask()
	var hidden := PackedFloat32Array()
	hidden.resize(40)
	var chars: String = level.CHARS
	for i in mini(chars.length(), 40):
		hidden[i] = 1.0 if chars[i] in DRAWN else 0.0
	_material.set_shader_parameter("hidden", hidden)
	var room: Rect2i = level._loaded()
	position = Vector2(room.position * TILE)
	for map in level._layers():
		RenderingServer.canvas_item_set_material(map.get_canvas_item(), _material.get_rid())
		_masked.append(map)
	if room.size.x <= 0 or room.size.y <= 0:
		return
	var w := room.size.x
	var h := room.size.y
	var size := Vector2(w, h) * TILE
	var colors: float = level.colors
	if level.scene_file_path.contains("/ascension/"):
		colors = 0.0

	# La grille du niveau, calques réunis, comme level_data.gd : grid[y][x] = caractères de la case
	var grid := []
	for y in h:
		var row := []
		row.resize(w)
		row.fill("")
		grid.append(row)
	for map in level._layers():
		for used in map.get_used_cells():
			var cell: Vector2i = used - room.position
			if cell.x < 0 or cell.y < 0 or cell.x >= w or cell.y >= h:
				continue
			var c: String = level._char_at(map, used)
			if c != ".":
				grid[cell.y][cell.x] += c

	# Fond noir de la salle (couleur de fond du jeu), et le décor du chapitre coupé à la salle
	var bg := Node2D.new()
	bg.z_index = -20
	bg.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	bg.draw.connect(func(): bg.draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK))
	add_child(bg)
	var backdrop := Backdrop.new()
	bg.add_child(backdrop)
	backdrop.setup(level.chapter, size, colors)
	backdrop.z_index = 0  # au-dessus du fond noir

	# Même lecture des cases que main.gd (_load_level)
	var is_solid := func(x: int, y: int) -> bool:
		if x < 0 or x >= w or y < 0:
			return true
		if y >= h:
			return false
		return _has_any(grid[y][x], SOLID_CHARS)
	var seen_solid := func(x: int, y: int) -> bool:
		if x < 0 or x >= w or y < 0 or y >= h:
			return is_solid.call(x, y)
		return _has_any(grid[y][x], SEEN_SOLID_CHARS)
	var looks_solid := func(x: int, y: int) -> bool:
		return seen_solid.call(x, y) or (x >= 0 and x < w and y >= 0 and y < h and _has_any(grid[y][x], ["%", "e"]))
	var covers := func(x: int, y: int, side: String) -> bool:
		if looks_solid.call(x, y):
			return true
		if x < 0 or x >= w or y < 0 or y >= h:
			return false
		for n in grid[y][x]:
			if Slopes.is_slope(n) and side in Slopes.COVERS[n]:
				return true
		return false

	var drawer := TilesDrawer.new()
	drawer.wall = Palette.wall(colors)
	drawer.rim = Palette.rim(colors)
	var bridge_cells := {}
	var occ_rects := []
	var start := Vector2.INF
	for y in h:
		for x in w:
			var here: String = grid[y][x]
			if here == "":
				continue
			var cell := Vector2i(x, y)
			var base := Vector2(x, y) * TILE
			# Fausse paroi (et sortie secrète) : dessinée comme un mur
			if "%" in here or "e" in here:
				drawer.solids.append(cell)
				var fake_rims := [cell, not looks_solid.call(x, y - 1), not looks_solid.call(x, y + 1),
					not looks_solid.call(x - 1, y), not looks_solid.call(x + 1, y)]
				if fake_rims.has(true):
					drawer.edges.append(fake_rims)
			for c in here:
				match c:
					"#", "r", "t", "g":
						var up: bool = not seen_solid.call(x, y - 1)
						var down: bool = not seen_solid.call(x, y + 1)
						var left: bool = not seen_solid.call(x - 1, y)
						var right: bool = not seen_solid.call(x + 1, y)
						var rims := [cell, not covers.call(x, y - 1, "b"), not covers.call(x, y + 1, "t"),
							not covers.call(x - 1, y, "r"), not covers.call(x + 1, y, "l")]
						if c == "#":
							drawer.solids.append(cell)
							if rims.has(true):
								drawer.edges.append(rims)
						else:
							drawer.shaped.append([cell, c] + rims.slice(1))
						if up or down or left or right:
							var r := Rect2(base, Vector2(TILE, TILE))
							occ_rects.append(r.grow_individual(-RIM if left else 0.0, -RIM if up else 0.0,
								-RIM if right else 0.0, -RIM if down else 0.0))
					"j", "k", "u", "n", "c", "d", "f", "h", "l", "m", "o", "s":
						drawer.slopes.append([cell, c])
						var inset := Geometry2D.offset_polygon(Slopes.shape(c, base), -3.0)
						if not inset.is_empty():
							occ_rects.append(inset[0])
					"^", "v", "<", ">":
						drawer.spikes.append([cell, c])
					"p":
						bridge_cells[cell] = true
					"P":
						start = base + Vector2(8, 16 - 7)
	# Ponts : une planche par suite de cases
	for cell in bridge_cells:
		if bridge_cells.has(cell - Vector2i(1, 0)):
			continue
		var length := 1
		while bridge_cells.has(cell + Vector2i(length, 0)):
			length += 1
		drawer.bridges.append([cell, length])
	add_child(drawer)

	# La poussière qui flotte dans la salle (main.gd, _add_dust)
	var dust := CPUParticles2D.new()
	dust.amount = 60
	dust.lifetime = 8.0
	dust.preprocess = 8.0
	dust.position = size * 0.5
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = size * 0.5
	dust.direction = Vector2(1, -0.3)
	dust.spread = 60
	dust.gravity = Vector2.ZERO
	dust.initial_velocity_min = 3
	dust.initial_velocity_max = 10
	dust.color = Color(Color.WHITE.lerp(Palette.GOLD, colors), 0.35)
	add_child(dust)

	if not dark:
		return
	# Dans le noir : la pénombre du jeu, et la lueur du fantôme à son départ, avec les ombres des murs
	var ambient := CanvasModulate.new()
	ambient.color = Palette.ambient(colors)
	add_child(ambient)
	var marker := level.get_node_or_null(level.TEST_MARKER) as Node2D
	if marker:
		start = level._offset_of(marker) - position
	if start != Vector2.INF:
		var light := PointLight2D.new()
		light.texture = Glow.make_light_texture()
		light.texture_scale = 2.0
		light.energy = 1.6
		light.color = Palette.light(colors)
		light.shadow_enabled = true
		light.shadow_filter = Light2D.SHADOW_FILTER_PCF5
		light.shadow_filter_smooth = 1.5
		light.position = start
		add_child(light)
	for shape in occ_rects:
		var poly := OccluderPolygon2D.new()
		if shape is Rect2:
			var r: Rect2 = shape
			poly.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		else:
			poly.polygon = shape
		var occ := LightOccluder2D.new()
		occ.occluder = poly
		add_child(occ)


func _has_any(here: String, chars: Array) -> bool:
	for c in here:
		if c in chars:
			return true
	return false
