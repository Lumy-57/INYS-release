# Décor de fond propre à chaque chapitre : silhouettes en deux plans de parallaxe
# derrière le niveau, et une petite ambiance de particules. Purement visuel :
# aucune collision, rien n'occulte la lumière.
extends Node2D

const Palette = preload("res://scripts/palette.gd")

const VIEW := Vector2(480, 270)
const FAR := 0.7    # part du mouvement de la caméra suivie par le plan lointain
const NEAR := 0.4   # idem pour le plan proche

var chapter := ""
var colors := 0.0  # épilogue : force des couleurs (palette.gd)
var room := Vector2.ZERO
var t := 0.0
var far: Node2D
var near: Node2D
var rng := RandomNumberGenerator.new()
# Formes tirées une fois pour que le décor reste le même à chaque mort
var shapes_far: Array = []
var shapes_near: Array = []
var drip_players: Array = []


func setup(chapter_name: String, room_size: Vector2, color_strength := 0.0) -> void:
	chapter = chapter_name
	colors = color_strength
	room = room_size
	z_index = -10
	rng.seed = hash(chapter) ^ hash(room)
	far = _layer(_draw_far)
	near = _layer(_draw_near)
	match chapter:
		"Le Seuil": _seuil()
		"Lumière et ombre": _lumiere()
		"Profondeurs": _profondeurs()
		"Clocher": _clocher()
		"Carillon": _carillon()
		"Poursuite": _poursuite()
		"Horloge": _horloge()
		"Dernière lueur": _lueur()
		"Regards": _regards()
		"Miroir": _miroir()
		"Compagnie": _compagnie()
		"Le matin": _matin()
		_: _seuil()
	_particles()
	if shapes_near.any(func(sh): return sh["kind"] == "drip"):
		for i in 3:
			var pl := AudioStreamPlayer.new()
			pl.bus = "SFX"
			pl.stream = _plip_stream()
			add_child(pl)
			drip_players.append(pl)


func _layer(fn: Callable) -> Node2D:
	var n := Node2D.new()
	var mat := CanvasItemMaterial.new()
	# Le fond se devine même hors de la lumière du fantôme
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	n.material = mat
	n.draw.connect(fn.bind(n))
	add_child(n)
	return n


func _process(delta: float) -> void:
	var before := t
	t += delta
	var cam := get_viewport().get_camera_2d()
	if cam:
		var off := cam.get_screen_center_position() - room * 0.5
		far.position = off * FAR
		near.position = off * NEAR
		if not drip_players.is_empty():
			_drip_sounds(before, cam.get_screen_center_position())
	_rumble_update()
	_gust_update()
	_glass_update(delta)
	far.queue_redraw()
	near.queue_redraw()


# Zone à couvrir dans le repère d'un plan, marge comprise
func _span() -> Rect2:
	return Rect2(-VIEW * 0.5, room + VIEW)


# --- Chapitres -------------------------------------------------------------

# Le Seuil : l'entrée d'une grotte sous la tour. Une voûte de roche, l'ouverture
# au loin d'où vient un peu de jour, de la mousse qui pend, et quelques gouttes
# qui perlent une à une au bout des concrétions, tombent et font des ronds.
# (Profondeurs, plus loin, est une grotte bien plus dense et sans jour.)
func _seuil() -> void:
	var s := _span()
	# Ouvertures sur le dehors, dans la paroi du fond
	var x := s.position.x + rng.randf_range(60, 160)
	while x < s.end.x:
		var w := rng.randf_range(70, 110)
		var h := w * rng.randf_range(0.8, 1.1)
		var base := room.y * rng.randf_range(0.55, 0.7)
		var pts := PackedVector2Array()
		for j in 14:
			var a := PI + PI * j / 13.0
			pts.append(Vector2(x + cos(a) * w * 0.5 * rng.randf_range(0.85, 1.05), base + sin(a) * h * rng.randf_range(0.85, 1.05)))
		pts.append(Vector2(x + w * 0.55, base + 8.0))
		pts.append(Vector2(x - w * 0.55, base + 8.0))
		shapes_far.append({"kind": "mouth", "pts": pts, "c": Vector2(x, base - h * 0.4), "w": w, "h": h, "base": base, "ph": rng.randf() * TAU})
		x += rng.randf_range(360, 520)
	# La voûte et le sol de la grotte, d'un seul tenant, déchiquetés
	var vault_top := PackedVector2Array([Vector2(s.position.x, s.position.y)])
	var floor_pts := PackedVector2Array([Vector2(s.position.x, s.end.y)])
	x = s.position.x
	while x <= s.end.x + 16.0:
		var y := 18.0 + rng.randf_range(-10, 14)
		if rng.randf() < 0.18:
			# Une grosse concrétion qui descend de la voûte
			var w := rng.randf_range(10, 20)
			vault_top.append(Vector2(x, y))
			vault_top.append(Vector2(x + w * 0.5, y + rng.randf_range(24, 56)))
			vault_top.append(Vector2(x + w, y))
			x += w
		else:
			vault_top.append(Vector2(x, y))
		floor_pts.append(Vector2(x, room.y - 10.0 - rng.randf_range(0, 18)))
		x += rng.randf_range(10, 22)
	vault_top.append(Vector2(x, s.position.y))
	floor_pts.append(Vector2(x, s.end.y))
	shapes_far.append({"kind": "vault", "pts": vault_top})
	shapes_far.append({"kind": "vault", "pts": floor_pts})
	# Strates de la roche, à peine marquées
	for i in int(s.get_area() / 16000.0):
		var p := Vector2(rng.randf_range(s.position.x, s.end.x), rng.randf_range(30.0, maxf(40.0, room.y - 30.0)))
		var line := PackedVector2Array()
		for j in 5:
			line.append(p + Vector2(j * rng.randf_range(10, 18), rng.randf_range(-2, 2)))
		shapes_far.append({"kind": "strata", "pts": line})
	# Mousse et racines fines qui pendent de la voûte
	for i in int(s.size.x / 80.0):
		shapes_near.append({"kind": "moss", "x": s.position.x + rng.randf_range(0, s.size.x), "len": rng.randf_range(16, 60), "ph": rng.randf() * TAU})
	# Les gouttes : chacune perle au bout de sa concrétion, à son rythme
	for i in int(s.size.x / 120.0) + 1:
		var top := -20.0
		var ledge := false
		if room.y > 320.0 and rng.randf() < 0.5:
			# Salles hautes : certaines gouttes tombent d'un surplomb à mi-hauteur
			top = rng.randf_range(room.y * 0.25, room.y * 0.65)
			ledge = true
		# Au plafond, la concrétion dépasse sous la voûte du fond
		var tip := top + (rng.randf_range(14, 30) if ledge else rng.randf_range(36, 60))
		var rock := PackedVector2Array()
		if ledge:
			var c := Vector2(0, top)
			for j in 7:
				rock.append(c + Vector2.from_angle(TAU * j / 7.0 + rng.randf_range(-0.3, 0.3)) * Vector2(22, 9) * rng.randf_range(0.7, 1.0))
		shapes_near.append({"kind": "drip", "x": s.position.x + rng.randf_range(0, s.size.x), "top": top, "tip": tip,
			"fall": rng.randf_range(80, 170), "period": rng.randf_range(2.6, 5.5), "ph": rng.randf_range(0, 6),
			"pitch": rng.randf_range(0.8, 1.3), "rock": rock})


# Lumière et ombre : hautes fenêtres ogivales et rais de lumière
func _lumiere() -> void:
	var s := _span()
	var x := s.position.x + 30.0
	while x < s.end.x:
		shapes_far.append({"kind": "window", "x": x, "w": 26.0, "h": room.y * 0.3, "ph": rng.randf() * TAU})
		x += rng.randf_range(110, 150)
	for i in int(s.size.x / 120.0):
		shapes_near.append({"kind": "column", "x": s.position.x + rng.randf_range(0, s.size.x), "w": rng.randf_range(10, 18)})


# Profondeurs : le temple de la terre. Au fond, des temples à degrés taillés dans la roche,
# portes sombres et glyphes de la terre (le triangle pointe en bas, barré) qui respirent à
# peine ; devant, de grands piliers sculptés pris dans les racines, et des filets de sable qui
# coulent des fissures de la voûte. De temps en temps le temple gronde : le sable coule plus
# fort et la poussière tombe.
func _profondeurs() -> void:
	var s := _span()
	# Temples à degrés, posés sur le sol du fond
	var x := s.position.x + rng.randf_range(20, 90)
	while x < s.end.x:
		var w := rng.randf_range(150, 260)
		var steps := rng.randi_range(4, 6)
		var step_h := rng.randf_range(16, 24)
		var base := room.y + 10.0
		shapes_far.append({"kind": "ziggurat", "x": x, "w": w, "steps": steps, "step_h": step_h, "base": base,
			"door": rng.randf_range(14, 22), "ph": rng.randf() * TAU})
		x += w + rng.randf_range(80, 220)
	# Blocs taillés épars sur la paroi, pour les salles hautes
	for i in int(s.get_area() / 12000.0):
		var c := Vector2(rng.randf_range(s.position.x, s.end.x), rng.randf_range(s.position.y, s.end.y))
		var size := Vector2(rng.randf_range(14, 34), rng.randf_range(8, 18))
		shapes_far.append({"kind": "block", "r": Rect2(c, size)})
	# Glyphes de la terre gravés dans la paroi du fond
	x = s.position.x + rng.randf_range(60, 160)
	while x < s.end.x:
		shapes_far.append({"kind": "glyph", "c": Vector2(x, rng.randf_range(room.y * 0.15, room.y * 0.45) + 20.0),
			"r": rng.randf_range(18, 30), "ph": rng.randf() * TAU})
		x += rng.randf_range(260, 420)
	# Piliers sculptés au premier plan, avec des racines qui s'y enroulent
	x = s.position.x + rng.randf_range(0, 80)
	while x < s.end.x:
		shapes_near.append({"kind": "pillar", "x": x, "w": rng.randf_range(18, 28), "bands": rng.randi_range(2, 4),
			"ph": rng.randf() * TAU, "broken": rng.randf() < 0.3, "cut": rng.randf_range(0.25, 0.6)})
		x += rng.randf_range(170, 300)
	for i in int(s.size.x / 110.0):
		shapes_near.append({"kind": "root", "x": s.position.x + rng.randf_range(0, s.size.x), "len": rng.randf_range(30, 100), "ph": rng.randf() * TAU})
	# Filets de sable qui coulent des fissures de la voûte
	for i in int(s.size.x / 140.0) + 1:
		shapes_near.append({"kind": "sand", "x": s.position.x + rng.randf_range(0, s.size.x),
			"len": rng.randf_range(room.y * 0.3, room.y + 40.0), "ph": rng.randf() * 10.0})
	_rumble_setup()


# Clocher : le temple du vent. Au fond, des nuages qui dérivent et des îles suspendues dans le
# vide, portant des pavillons ouverts à tous les vents ; des glyphes de l'air (le triangle pointe
# en haut, barré) gravés dans le ciel. Devant, de hautes arches ajourées d'où pendent de longues
# bannières, et des traînées de vent qui filent. De temps en temps une rafale passe : les
# bannières claquent, les traînées s'emballent, on l'entend souffler.
func _clocher() -> void:
	var s := _span()
	# Nuages qui dérivent lentement vers la droite
	for i in int(s.size.x / 150.0) + 3:
		shapes_far.append({"kind": "cloud", "x0": rng.randf_range(0, s.size.x), "y": rng.randf_range(s.position.y + 10.0, room.y * 0.85),
			"w": rng.randf_range(60, 150), "h": rng.randf_range(7, 15), "v": rng.randf_range(3, 9)})
	# Îles flottantes, avec ou sans pavillon
	var x := s.position.x + rng.randf_range(20, 120)
	while x < s.end.x:
		shapes_far.append({"kind": "isle", "x": x, "y": rng.randf_range(room.y * 0.3, room.y * 0.8), "w": rng.randf_range(70, 130),
			"ph": rng.randf() * TAU, "pavilion": rng.randf() < 0.7})
		x += rng.randf_range(200, 360)
	# Glyphes de l'air dans le ciel du fond
	x = s.position.x + rng.randf_range(60, 160)
	while x < s.end.x:
		shapes_far.append({"kind": "air_glyph", "c": Vector2(x, rng.randf_range(room.y * 0.1, room.y * 0.4) + 20.0),
			"r": rng.randf_range(16, 26), "ph": rng.randf() * TAU})
		x += rng.randf_range(280, 440)
	# Hautes arches au premier plan, chacune avec ses bannières
	x = s.position.x + rng.randf_range(0, 100)
	while x < s.end.x:
		shapes_near.append({"kind": "arch", "x": x, "w": rng.randf_range(56, 90), "pw": rng.randf_range(9, 14),
			"top": rng.randf_range(room.y * 0.12, room.y * 0.4), "len": rng.randf_range(50, 110), "ph": rng.randf() * TAU})
		x += rng.randf_range(260, 420)
	# Traînées de vent
	for i in int(s.get_area() / 16000.0) + 6:
		shapes_near.append({"kind": "streak", "x0": rng.randf_range(0, s.size.x), "y": rng.randf_range(s.position.y, s.end.y),
			"len": rng.randf_range(18, 60), "v": rng.randf_range(50, 110), "ph": rng.randf() * TAU})
	_gust_setup()


# Carillon : le temple du temps. Au fond, un grand cadran de pierre aux anneaux concentriques
# qui avancent d'un cran à chaque bascule des blocs rythmés, des glyphes du temps (deux
# triangles pointe contre pointe dans un cercle) qui s'allument sur la bascule, et de grands
# sabliers pendus à leurs chaînes, dont le sable coule. Devant, une colonnade et ses linteaux,
# et des contrepoids qui montent et descendent en deux familles, chacune sur son temps, comme
# les deux sortes de blocs. Les grands sabliers se retournent avec ceux du fantôme, et d'eux-
# mêmes toutes les huit mesures (avec la phrase de la musique) : un choc de pierre, le sable
# qui repart.
func _carillon() -> void:
	var s := _span()
	# Cadrans, assez espacés pour qu'on n'en voie qu'un à la fois
	var x := s.position.x + rng.randf_range(120, 220)
	var dir := 1.0
	while x < s.end.x:
		shapes_far.append({"kind": "dial", "c": Vector2(x, rng.randf_range(room.y * 0.3, room.y * 0.5)),
			"r": rng.randf_range(90, 130), "dir": dir, "ph": rng.randf() * TAU})
		dir = -dir
		x += rng.randf_range(520, 720)
	# Glyphes du temps
	x = s.position.x + rng.randf_range(40, 140)
	while x < s.end.x:
		shapes_far.append({"kind": "time_glyph", "c": Vector2(x, rng.randf_range(room.y * 0.08, room.y * 0.35) + 20.0),
			"r": rng.randf_range(12, 20), "phase": rng.randi_range(0, 1)})
		x += rng.randf_range(240, 380)
	# Grands sabliers pendus
	x = s.position.x + rng.randf_range(60, 200)
	while x < s.end.x:
		shapes_far.append({"kind": "great_glass", "x": x, "y": rng.randf_range(room.y * 0.25, room.y * 0.6),
			"h": rng.randf_range(44, 70), "ph": rng.randf() * TAU})
		x += rng.randf_range(260, 420)
	# En bas, des socles à degrés qui portent chacun un grand sablier posé
	x = s.position.x + rng.randf_range(200, 380)
	while x < s.end.x:
		var h := rng.randf_range(40, 60)
		var base := room.y * rng.randf_range(0.82, 0.95)
		shapes_far.append({"kind": "plinth", "x": x, "w": rng.randf_range(90, 140), "y": base})
		shapes_far.append({"kind": "great_glass", "x": x, "y": base - 3 * 8.0 - h * 0.5 - 4.0, "h": h, "ph": rng.randf() * TAU,
			"stand": true})
		x += rng.randf_range(420, 640)
	# Colonnade au premier plan, reliée par des linteaux
	x = s.position.x + rng.randf_range(0, 60)
	var top := rng.randf_range(room.y * 0.08, room.y * 0.22)
	while x < s.end.x:
		var w := rng.randf_range(16, 22)
		shapes_near.append({"kind": "column", "x": x, "w": w, "top": top})
		var gap := rng.randf_range(150, 240)
		shapes_near.append({"kind": "lintel", "x": x - 6.0, "w": gap + w + 12.0, "y": top})
		x += gap
		if rng.randf() < 0.35:
			top = rng.randf_range(room.y * 0.08, room.y * 0.22)
	# Contrepoids sur leurs chaînes, entre les colonnes
	x = s.position.x + rng.randf_range(40, 110)
	var fam := 0
	while x < s.end.x:
		shapes_near.append({"kind": "weight", "x": x, "len": rng.randf_range(room.y * 0.2, room.y * 0.65),
			"w": rng.randf_range(10, 15), "phase": fam})
		fam = 1 - fam
		x += rng.randf_range(70, 140)
	_glass_setup()


# Poursuite : des miroirs brisés où l'ombre s'est échappée, des volutes qui montent du bas
func _poursuite() -> void:
	var s := _span()
	var x := s.position.x + 20.0
	while x < s.end.x:
		var w := rng.randf_range(34, 50)
		var h := w * rng.randf_range(1.6, 2.2)
		var y := rng.randf_range(s.position.y + 20.0, maxf(s.position.y + 30.0, room.y * 0.5 - h * 0.5))
		var cracks: Array = []
		var o := Vector2(rng.randf_range(0.3, 0.7) * w, rng.randf_range(0.3, 0.6) * h)
		for i in 5:
			cracks.append(o + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(w * 0.4, h * 0.6))
		shapes_far.append({"kind": "mirror", "pos": Vector2(x, y), "w": w, "h": h, "o": o, "cracks": cracks, "ph": rng.randf() * TAU})
		x += w + rng.randf_range(60, 110)
	for i in int(s.size.x / 50.0):
		shapes_near.append({"kind": "wisp", "x": s.position.x + rng.randf_range(0, s.size.x), "len": rng.randf_range(60, 180), "ph": rng.randf() * TAU})


# Horloge : engrenages qui tournent, balancier, aiguilles géantes
func _horloge() -> void:
	var s := _span()
	var x := s.position.x + 40.0
	var dir := 1.0
	while x < s.end.x:
		var r := rng.randf_range(24, 48)
		shapes_far.append({"kind": "gear", "c": Vector2(x, rng.randf_range(room.y * 0.15, room.y * 0.75)), "r": r, "teeth": int(r / 4.0), "spin": dir * 12.0 / r})
		dir = -dir
		x += r * 2.0 + rng.randf_range(20, 80)
	for i in maxi(1, int(s.size.x / 320.0)):
		shapes_near.append({"kind": "pendulum", "x": s.position.x + (i + 0.5) * s.size.x / maxi(1, int(s.size.x / 320.0)), "len": room.y * 0.55, "ph": rng.randf() * TAU})


# Dernière lueur : la sortie, une grande clarté au loin, des murs qui se fissurent
func _lueur() -> void:
	var s := _span()
	shapes_far.append({"kind": "dawn", "c": Vector2(room.x * 0.5, -room.y * 0.15)})
	for i in int(s.size.x / 50.0):
		var x := s.position.x + rng.randf_range(0, s.size.x)
		var pts := PackedVector2Array([Vector2(x, s.end.y)])
		var y := s.end.y
		while y > room.y * 0.2:
			y -= rng.randf_range(12, 30)
			x += rng.randf_range(-10, 10)
			pts.append(Vector2(x, y))
		shapes_far.append({"kind": "crack", "pts": pts, "ph": rng.randf() * TAU})
	for i in int(s.size.x / 140.0):
		shapes_near.append({"kind": "ruin", "x": s.position.x + rng.randf_range(0, s.size.x), "w": rng.randf_range(14, 30), "h": rng.randf_range(room.y * 0.2, room.y * 0.6)})


# Regards : des gradins de silhouettes qui observent, derrière de hautes fenêtres.
# Pas d'yeux dans le fond, pour ne jamais confondre avec les yeux du jeu.
func _regards() -> void:
	var s := _span()
	var x := s.position.x
	while x < s.end.x:
		shapes_far.append({"kind": "window_frame", "x": x, "w": 70.0, "top": room.y * 0.1, "h": room.y * 0.55})
		x += 96.0
	for row in 3:
		var y := room.y * (0.35 + row * 0.12)
		x = s.position.x + rng.randf_range(0, 12)
		while x < s.end.x:
			shapes_far.append({"kind": "watcher", "x": x, "y": y, "s": rng.randf_range(0.85, 1.15), "ph": rng.randf() * TAU})
			x += rng.randf_range(14, 22)
	for i in int(s.size.x / 120.0):
		shapes_near.append({"kind": "curtain", "x": s.position.x + rng.randf_range(0, s.size.x), "w": rng.randf_range(20, 40), "ph": rng.randf() * TAU})


# Miroir : des cadres de miroir disposés en symétrie autour du milieu de la salle,
# et des éclats qui flottent
func _miroir() -> void:
	var s := _span()
	var mid := room.x * 0.5
	var d := 30.0
	while mid + d < s.end.x:
		var w := rng.randf_range(30, 46)
		var h := w * rng.randf_range(1.6, 2.3)
		var y := rng.randf_range(room.y * 0.08, maxf(room.y * 0.1, room.y * 0.55 - h))
		for side in [-1.0, 1.0]:
			shapes_far.append({"kind": "frame", "pos": Vector2(mid + side * d - (w if side < 0.0 else 0.0), y), "w": w, "h": h, "ph": rng.randf() * TAU})
		d += w + rng.randf_range(40, 80)
	shapes_far.append({"kind": "axis", "x": mid})
	for i in int(s.get_area() / 14000.0):
		var c := Vector2(rng.randf_range(s.position.x, s.end.x), rng.randf_range(s.position.y, s.end.y))
		shapes_near.append({"kind": "shard", "c": c, "r": rng.randf_range(3, 8), "ph": rng.randf() * TAU})


# Compagnie : des arches effondrées au loin, et des grappes de petites lueurs
# qui flottent ensemble, jamais seules
func _compagnie() -> void:
	var s := _span()
	var x := s.position.x
	while x < s.end.x:
		shapes_far.append({"kind": "ruin", "x": x, "w": rng.randf_range(16, 28), "h": rng.randf_range(room.y * 0.25, room.y * 0.7)})
		x += rng.randf_range(70, 130)
	for i in maxi(int(s.get_area() / 30000.0), 3):
		var c := Vector2(rng.randf_range(s.position.x, s.end.x), rng.randf_range(s.position.y, s.end.y))
		var dots := []
		for j in rng.randi_range(3, 5):
			dots.append(Vector2(rng.randf_range(-9, 9), rng.randf_range(-6, 6)))
		shapes_near.append({"kind": "glow", "c": c, "dots": dots, "ph": rng.randf() * TAU})
# Le matin (épilogue) : les fenêtres de Regards devenues vitraux, des rais de soleil,
# et du lierre qui a poussé pendant la nuit
func _matin() -> void:
	var s := _span()
	var x := s.position.x + rng.randf_range(0, 30)
	var k := 0
	while x < s.end.x:
		var w := rng.randf_range(44, 60)
		shapes_far.append({"kind": "stained", "x": x, "w": w, "top": room.y * 0.12 + rng.randf_range(-8, 8), "h": room.y * rng.randf_range(0.4, 0.55), "k": k, "ph": rng.randf() * TAU})
		x += w + rng.randf_range(50, 90)
		k += 3
	for i in int(s.size.x / 110.0):
		shapes_near.append({"kind": "sunray", "x": s.position.x + rng.randf_range(0, s.size.x), "w": rng.randf_range(18, 40), "ph": rng.randf() * TAU})
	for i in int(s.size.x / 70.0):
		shapes_near.append({"kind": "ivy", "x": s.position.x + rng.randf_range(0, s.size.x), "len": rng.randf_range(30, 110), "ph": rng.randf() * TAU})


# --- Dessin ----------------------------------------------------------------

# Toujours plus sombre que les murs, pour que le niveau reste lisible
const FAR_COL := Color(0.075, 0.075, 0.075)
const NEAR_COL := Color(0.055, 0.055, 0.055)


func _draw_far(n: Node2D) -> void:
	for sh in shapes_far:
		_shape(n, sh, FAR_COL)


func _draw_near(n: Node2D) -> void:
	for sh in shapes_near:
		_shape(n, sh, NEAR_COL)


func _shape(n: Node2D, sh: Dictionary, col: Color) -> void:
	var s := _span()
	match sh["kind"]:
		"mouth":
			# Le jour qui entre, très atténué : un halo, puis l'ouverture elle-même
			var c: Vector2 = sh["c"]
			var a := 0.012 + 0.004 * sin(t * 0.4 + sh["ph"])
			for i in 6:
				n.draw_circle(c, sh["w"] * (0.5 + i * 0.22), Color(1, 1, 1, a))
			n.draw_colored_polygon(sh["pts"], Color(0.115, 0.115, 0.115))
			# Au loin, dehors : la silhouette de la tour
			var bx: float = c.x + sh["w"] * 0.12
			var base: float = sh["base"]
			n.draw_rect(Rect2(bx - 5, base - sh["h"] * 0.75, 10, sh["h"] * 0.75 + 8), Color(0.085, 0.085, 0.085))
			n.draw_rect(Rect2(bx - 1, base - sh["h"] * 0.68, 2, 2), Color(1, 1, 1, 0.06 + 0.04 * sin(t * 1.3 + sh["ph"])))
			# Un voile de jour qui descend dans la grotte
			n.draw_polygon(
				PackedVector2Array([Vector2(c.x - sh["w"] * 0.4, base), Vector2(c.x + sh["w"] * 0.4, base), Vector2(c.x + sh["w"] * 0.9, s.end.y), Vector2(c.x - sh["w"] * 0.6, s.end.y)]),
				PackedColorArray([Color(1, 1, 1, a * 2.5), Color(1, 1, 1, a * 2.5), Color(1, 1, 1, 0), Color(1, 1, 1, 0)]))
		"vault":
			n.draw_colored_polygon(sh["pts"], col)
		"strata":
			n.draw_polyline(sh["pts"], Color(0.06, 0.06, 0.06), 1.0)
		"moss":
			var pts := PackedVector2Array()
			for i in 6:
				var k := i / 5.0
				pts.append(Vector2(sh["x"] + sin(k * 4.0 + sh["ph"]) * 2.0 + sin(t * 0.7 + sh["ph"]) * 1.5 * k, -20.0 + k * sh["len"]))
			n.draw_polyline(pts, col, 1.0)
			for i in range(1, 6):
				n.draw_line(pts[i], pts[i] + Vector2(2.5 if i % 2 == 0 else -2.5, -2), col, 1.0)
		"drip":
			_drip(n, sh, col)
		"window":
			var x: float = sh["x"]
			var w: float = sh["w"]
			var h: float = sh["h"]
			var top := room.y * 0.12
			var glow := 0.1 + 0.02 * sin(t * 0.7 + sh["ph"])
			var pane := Color(glow, glow, glow)
			n.draw_rect(Rect2(x, top + w * 0.5, w, h), pane)
			n.draw_colored_polygon(PackedVector2Array([Vector2(x, top + w * 0.5), Vector2(x + w * 0.5, top - w * 0.3), Vector2(x + w, top + w * 0.5)]), pane)
			n.draw_line(Vector2(x + w * 0.5, top), Vector2(x + w * 0.5, top + h + w * 0.5), Color.BLACK, 2.0)
			n.draw_line(Vector2(x, top + w * 0.5 + h * 0.45), Vector2(x + w, top + w * 0.5 + h * 0.45), Color.BLACK, 2.0)
			# Rai de lumière qui descend en biais
			var a := 0.05 + 0.02 * sin(t * 0.5 + sh["ph"])
			var base := top + w * 0.5 + h
			var drop := s.end.y - base
			n.draw_polygon(
				PackedVector2Array([Vector2(x, base), Vector2(x + w, base), Vector2(x + w + drop * 0.45, s.end.y), Vector2(x + drop * 0.35, s.end.y)]),
				PackedColorArray([Color(1, 1, 1, a), Color(1, 1, 1, a), Color(1, 1, 1, 0), Color(1, 1, 1, 0)]))
		"column":
			n.draw_rect(Rect2(sh["x"], s.position.y, sh["w"], s.size.y), col)
		"ziggurat":
			var x: float = sh["x"]
			var w: float = sh["w"]
			var hs: float = sh["step_h"]
			var base: float = sh["base"]
			var n_steps: int = sh["steps"]
			for i in n_steps:
				var inset := w * 0.5 * i / float(n_steps)
				n.draw_rect(Rect2(x + inset, base - hs * (i + 1), w - inset * 2.0, hs + 1.0), col)
				n.draw_line(Vector2(x + inset, base - hs * (i + 1)), Vector2(x + w - inset, base - hs * (i + 1)), Color(0.095, 0.095, 0.095), 1.0)
			# Le sanctuaire au sommet et sa porte, d'où sort une lueur très faible
			var top := base - hs * n_steps
			var dw: float = sh["door"]
			n.draw_rect(Rect2(x + w * 0.5 - dw, top - dw * 1.6, dw * 2.0, dw * 1.6 + 1.0), col)
			var glow := 0.05 + 0.02 * sin(t * 0.5 + sh["ph"])
			n.draw_rect(Rect2(x + w * 0.5 - dw * 0.35, top - dw * 1.1, dw * 0.7, dw * 1.1), Color(glow, glow, glow))
			# L'escalier qui monte au milieu
			n.draw_rect(Rect2(x + w * 0.5 - 6.0, top, 12.0, hs * n_steps), Color(0.06, 0.06, 0.06))
		"block":
			var r: Rect2 = sh["r"]
			n.draw_rect(r, col)
			n.draw_line(r.position, r.position + Vector2(r.size.x, 0), Color(0.095, 0.095, 0.095), 1.0)
		"glyph":
			# Glyphe de la terre : un cercle, le triangle pointe en bas, une barre au tiers bas
			var c: Vector2 = sh["c"]
			var r: float = sh["r"]
			var a := 0.07 + 0.04 * sin(t * 0.35 + sh["ph"]) + 0.08 * rumble_k
			var gc := Color(1, 1, 1, a)
			n.draw_arc(c, r * 1.35, 0, TAU, 40, gc, 1.0)
			var p1 := c + Vector2(-r, -r * 0.6)
			var p2 := c + Vector2(r, -r * 0.6)
			var p3 := c + Vector2(0, r * 1.05)
			n.draw_polyline(PackedVector2Array([p1, p2, p3, p1]), gc, 1.0)
			n.draw_line(c + Vector2(-r * 0.6, r * 0.1), c + Vector2(r * 0.6, r * 0.1), gc, 1.0)
		"pillar":
			var x: float = sh["x"]
			var w: float = sh["w"]
			var top := s.position.y
			if sh["broken"]:
				# Pilier brisé : il s'arrête net, en biais, à mi-hauteur
				top = room.y * float(sh["cut"])
				n.draw_colored_polygon(PackedVector2Array([Vector2(x - 2, top + 6), Vector2(x + w * 0.4, top - 4),
					Vector2(x + w * 0.7, top + 2), Vector2(x + w + 2, top - 2), Vector2(x + w + 2, top + 10), Vector2(x - 2, top + 10)]), col)
			else:
				# Chapiteau
				n.draw_rect(Rect2(x - 5, 26, w + 10, 7), col)
				n.draw_rect(Rect2(x - 3, 33, w + 6, 4), col)
			n.draw_rect(Rect2(x, top, w, s.end.y - top), col)
			# Socle
			n.draw_rect(Rect2(x - 4, room.y - 14, w + 8, s.end.y - room.y + 14), col)
			# Bandes gravées
			var span: float = room.y - 14.0 - maxf(top, 37.0)
			for i in int(sh["bands"]):
				var y: float = maxf(top, 37.0) + span * (i + 1) / (float(sh["bands"]) + 1.0)
				n.draw_line(Vector2(x + 2, y), Vector2(x + w - 2, y), Color(0.085, 0.085, 0.085), 2.0)
				n.draw_line(Vector2(x + 2, y + 3), Vector2(x + w - 2, y + 3), Color(0.085, 0.085, 0.085), 1.0)
			# Une racine qui s'enroule autour
			var pts := PackedVector2Array()
			var y0 := maxf(top, 37.0)
			for i in 24:
				var k := i / 23.0
				var y := y0 + k * (room.y - 14.0 - y0)
				pts.append(Vector2(x + w * 0.5 + sin(k * 9.0 + sh["ph"]) * (w * 0.5 + 2.0), y))
			n.draw_polyline(pts, Color(0.035, 0.035, 0.035), 2.0)
		"sand":
			_sand(n, sh)
		"cloud":
			var w: float = sh["w"]
			var h: float = sh["h"]
			var cx: float = s.position.x + fposmod(float(sh["x0"]) + t * float(sh["v"]) * (1.0 + gust_k), s.size.x + w * 2.0) - w
			var cy: float = sh["y"]
			for j in 3:
				var e := PackedVector2Array()
				var ox := (j - 1) * w * 0.3
				var rx := w * (0.5 if j == 1 else 0.33)
				var ry := h * (1.0 if j == 1 else 0.7)
				for a in 16:
					e.append(Vector2(cx + ox, cy) + Vector2(cos(TAU * a / 16.0) * rx, sin(TAU * a / 16.0) * ry))
				n.draw_colored_polygon(e, col)
		"isle":
			var x: float = sh["x"]
			var w: float = sh["w"]
			var y: float = float(sh["y"]) + sin(t * 0.3 + sh["ph"]) * 3.0
			# Le rocher, pointe en bas, arraché au sol
			n.draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w * 0.8, y + w * 0.18),
				Vector2(x + w * 0.62, y + w * 0.45), Vector2(x + w * 0.45, y + w * 0.32), Vector2(x + w * 0.3, y + w * 0.5),
				Vector2(x + w * 0.15, y + w * 0.16)]), col)
			if sh["pavilion"]:
				# Pavillon ouvert : quatre colonnes fines et un toit aux coins relevés
				var pw := w * 0.6
				var px := x + (w - pw) * 0.5
				var ph := w * 0.32
				for k in 4:
					n.draw_rect(Rect2(px + k * (pw - 3.0) / 3.0, y - ph, 3, ph), col)
				n.draw_colored_polygon(PackedVector2Array([Vector2(px - 8, y - ph - 2), Vector2(px + pw * 0.5, y - ph - 14),
					Vector2(px + pw + 8, y - ph - 2), Vector2(px + pw + 4, y - ph + 2), Vector2(px - 4, y - ph + 2)]), col)
				# Une lueur très faible au cœur du pavillon
				var glow := 0.05 + 0.02 * sin(t * 0.5 + sh["ph"])
				n.draw_rect(Rect2(px + pw * 0.4, y - ph * 0.6, pw * 0.2, ph * 0.6), Color(glow, glow, glow))
		"air_glyph":
			# Glyphe de l'air : un cercle, le triangle pointe en haut, une barre au tiers haut
			var c: Vector2 = sh["c"]
			var r: float = sh["r"]
			var a := 0.07 + 0.04 * sin(t * 0.35 + sh["ph"]) + 0.08 * gust_k
			var gc := Color(1, 1, 1, a)
			n.draw_arc(c, r * 1.35, 0, TAU, 40, gc, 1.0)
			var p1 := c + Vector2(-r, r * 0.6)
			var p2 := c + Vector2(r, r * 0.6)
			var p3 := c + Vector2(0, -r * 1.05)
			n.draw_polyline(PackedVector2Array([p1, p2, p3, p1]), gc, 1.0)
			n.draw_line(c + Vector2(-r * 0.6, -r * 0.1), c + Vector2(r * 0.6, -r * 0.1), gc, 1.0)
		"arch":
			var x: float = sh["x"]
			var w: float = sh["w"]
			var pw: float = sh["pw"]
			var top: float = sh["top"]
			var rad := w * 0.5
			# Deux colonnes, l'arc en plein cintre, un petit toit au-dessus
			n.draw_rect(Rect2(x - pw, top, pw, s.end.y - top), col)
			n.draw_rect(Rect2(x + w, top, pw, s.end.y - top), col)
			n.draw_arc(Vector2(x + rad, top), rad + pw * 0.5, PI, TAU, 24, col, pw)
			n.draw_rect(Rect2(x - pw - 6, top - rad - pw - 6, w + pw * 2.0 + 12, 6), col)
			n.draw_rect(Rect2(x - pw - 2, room.y - 12, pw + 4, s.end.y - room.y + 12), col)
			n.draw_rect(Rect2(x + w - 2, room.y - 12, pw + 4, s.end.y - room.y + 12), col)
			# Bannières accrochées sous l'arc, qui ondulent et claquent dans la rafale
			for b in 2:
				var bx := x + rad + (b * 2 - 1) * rad * 0.45
				var by := top - rad * 0.75
				var length: float = sh["len"] * (1.0 - b * 0.25)
				var wind := 0.35 + 0.65 * gust_k
				var pts := PackedVector2Array()
				for i in 12:
					var k := i / 11.0
					var flap := sin(k * 5.0 - t * (2.0 + 5.0 * gust_k) + sh["ph"] + b) * (3.0 + 4.0 * gust_k) * k
					pts.append(Vector2(bx + k * length * 0.6 * wind + flap, by + k * length * (1.0 - 0.45 * wind)))
				n.draw_polyline(pts, col, 4.0)
		"streak":
			var length: float = sh["len"]
			var x: float = s.position.x + fposmod(float(sh["x0"]) + t * float(sh["v"]) * (1.0 + 2.5 * gust_k), s.size.x + length) - length
			var y: float = float(sh["y"]) + sin(t * 1.3 + sh["ph"]) * 3.0
			var a := 0.05 + 0.12 * gust_k
			n.draw_line(Vector2(x, y), Vector2(x + length * (1.0 + gust_k), y), Color(1, 1, 1, a), 1.0)
		"stalactite":
			n.draw_colored_polygon(PackedVector2Array([Vector2(sh["x"], s.position.y), Vector2(sh["x"] + sh["w"], s.position.y), Vector2(sh["x"] + sh["w"] * 0.5, sh["len"])]), col)
		"stalagmite":
			n.draw_colored_polygon(PackedVector2Array([Vector2(sh["x"], s.end.y), Vector2(sh["x"] + sh["w"] * 0.5, room.y - sh["len"]), Vector2(sh["x"] + sh["w"], s.end.y)]), col)
		"rock":
			n.draw_colored_polygon(sh["pts"], col)
		"root":
			var pts := PackedVector2Array()
			for i in 8:
				var k := i / 7.0
				pts.append(Vector2(sh["x"] + sin(k * 5.0 + sh["ph"]) * 4.0 + sin(t * 0.6 + sh["ph"]) * 2.0 * k, -20.0 + k * sh["len"]))
			n.draw_polyline(pts, col, 2.0)
		"dial":
			_dial(n, sh, col)
		"time_glyph":
			# Glyphe du temps : un cercle, deux triangles pointe contre pointe. Il s'allume quand
			# vient son temps (la moitié du cycle des blocs qui lui correspond)
			var c: Vector2 = sh["c"]
			var r: float = sh["r"]
			var lit := _half_index() % 2 == int(sh["phase"])
			var a := 0.06 + (0.14 * _switch_flash() + 0.04 if lit else 0.0)
			var gc := Color(1, 1, 1, a)
			n.draw_arc(c, r * 1.4, 0, TAU, 40, gc, 1.0)
			n.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, -r), c + Vector2(r * 0.7, -r), c + Vector2(-r * 0.7, r),
				c + Vector2(r * 0.7, r), c + Vector2(-r * 0.7, -r)]), gc, 1.0)
		"great_glass":
			_great_glass(n, sh, col)
		"plinth":
			# Trois degrés de pierre, et le sol qui part jusqu'en bas
			var x: float = sh["x"]
			var w: float = sh["w"]
			var y: float = sh["y"]
			for k in 3:
				var kw := w * (1.0 - k * 0.22)
				n.draw_rect(Rect2(x - kw * 0.5, y - (k + 1) * 8.0, kw, 8.0), col)
			n.draw_rect(Rect2(x - w * 0.5 - 10.0, y, w + 20.0, s.end.y - y), col)
		"column":
			var x: float = sh["x"]
			var w: float = sh["w"]
			var top: float = sh["top"]
			n.draw_rect(Rect2(x, top, w, s.end.y - top), col)
			# Chapiteau et base, plus larges ; cannelures plus sombres
			n.draw_rect(Rect2(x - 4, top, w + 8, 6), col)
			n.draw_rect(Rect2(x - 2, top + 6, w + 4, 3), col)
			n.draw_rect(Rect2(x - 4, room.y - 10, w + 8, s.end.y - room.y + 10), col)
			for k in 3:
				var fx := x + w * (k + 1) / 4.0
				n.draw_line(Vector2(fx, top + 12), Vector2(fx, room.y - 14), Color(0.035, 0.035, 0.035), 1.0)
		"lintel":
			var y: float = sh["y"]
			n.draw_rect(Rect2(sh["x"], y - 14, sh["w"], 14), col)
			# Frise : de petits sabliers gravés, qui s'éclairent un peu sur la bascule
			var a := 0.035 + 0.05 * _switch_flash()
			var fx: float = sh["x"] + 14.0
			while fx < sh["x"] + sh["w"] - 10.0:
				n.draw_polyline(PackedVector2Array([Vector2(fx - 3, y - 11), Vector2(fx + 3, y - 11), Vector2(fx - 3, y - 3),
					Vector2(fx + 3, y - 3), Vector2(fx - 3, y - 11)]), Color(1, 1, 1, a), 1.0)
				fx += 28.0
		"weight":
			_weight(n, sh, col)
		"gear":
			var c: Vector2 = sh["c"]
			var r: float = sh["r"]
			var rot: float = t * sh["spin"]
			var n_teeth: int = sh["teeth"]
			var pts := PackedVector2Array()
			for i in n_teeth * 2:
				var a := rot + TAU * i / (n_teeth * 2.0)
				var rr := r if i % 2 == 0 else r * 0.85
				pts.append(c + Vector2.from_angle(a - 0.08) * rr)
				pts.append(c + Vector2.from_angle(a + 0.08) * rr)
			n.draw_colored_polygon(pts, col)
			n.draw_circle(c, r * 0.55, Color.BLACK)
			for i in 4:
				var a := rot + TAU * i / 4.0
				n.draw_line(c, c + Vector2.from_angle(a) * r * 0.6, col, 3.0)
			n.draw_circle(c, r * 0.12, col)
		"pendulum":
			var ang := sin(t * 1.6 + sh["ph"]) * 0.35
			var top := Vector2(sh["x"], -10.0)
			var bob: Vector2 = top + Vector2.from_angle(PI / 2 - ang) * sh["len"]
			n.draw_line(top, bob, col, 2.0)
			n.draw_circle(bob, 12.0, col)
		"dawn":
			# Clarté douce qui pulse lentement, plus forte au centre
			var c: Vector2 = sh["c"]
			var pulse := 1.0 + 0.05 * sin(t * 0.6)
			for i in 14:
				var r := (40.0 + i * 22.0) * pulse
				n.draw_circle(c, r, Color(1, 1, 1, 0.012))
		"crack":
			var a := 0.05 + 0.04 * maxf(0.0, sin(t * 0.8 + sh["ph"]))
			n.draw_polyline(sh["pts"], Color(1, 1, 1, a), 1.0)
		"ruin":
			n.draw_rect(Rect2(sh["x"], s.end.y - sh["h"], sh["w"], sh["h"] + 10), col)
			n.draw_colored_polygon(PackedVector2Array([Vector2(sh["x"], s.end.y - sh["h"]), Vector2(sh["x"] + sh["w"] * 0.4, s.end.y - sh["h"] - 10), Vector2(sh["x"] + sh["w"], s.end.y - sh["h"] + 4)]), col)
		"window_frame":
			var r := Rect2(sh["x"], sh["top"], sh["w"], sh["h"])
			n.draw_rect(r.grow(5), col)
			n.draw_rect(r, Color(0.035, 0.035, 0.035))
			n.draw_line(Vector2(r.position.x + r.size.x * 0.5, r.position.y), Vector2(r.position.x + r.size.x * 0.5, r.end.y), col, 3.0)
		"watcher":
			# Tête et épaules, qui se tournent très lentement
			var p := Vector2(sh["x"] + sin(t * 0.3 + sh["ph"]) * 1.5, sh["y"])
			var k: float = sh["s"]
			var dark := Color(0.02, 0.02, 0.02)
			n.draw_circle(p + Vector2(0, -9) * k, 4.0 * k, dark)
			n.draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 4) * k, p + Vector2(-5, -4) * k, p + Vector2(5, -4) * k, p + Vector2(7, 4) * k]), dark)
		"curtain":
			var pts := PackedVector2Array()
			var w: float = sh["w"]
			for i in 9:
				var k := i / 8.0
				pts.append(Vector2(sh["x"] + sin(k * 6.0 + t * 0.4 + sh["ph"]) * 3.0, s.position.y + k * s.size.y))
			for i in range(8, -1, -1):
				var k := i / 8.0
				pts.append(Vector2(sh["x"] + w + sin(k * 6.0 + t * 0.4 + sh["ph"] + 1.0) * 3.0, s.position.y + k * s.size.y))
			n.draw_colored_polygon(pts, col)
		"frame":
			var r := Rect2(sh["pos"], Vector2(sh["w"], sh["h"]))
			var glint := 0.08 + 0.02 * sin(t * 0.7 + sh["ph"])
			n.draw_rect(r.grow(4), col)
			n.draw_rect(r, Color(glint, glint, glint))
			# Reflet oblique qui glisse sur le verre
			var y := fposmod(t * 18.0 + sh["ph"] * 30.0, r.size.y + 30.0) - 15.0
			n.draw_line(Vector2(r.position.x + 3, r.position.y + clampf(y + 10.0, 0.0, r.size.y)), Vector2(r.end.x - 3, r.position.y + clampf(y - 10.0, 0.0, r.size.y)), Color(1, 1, 1, 0.06), 2.0)
		"axis":
			n.draw_line(Vector2(sh["x"], s.position.y), Vector2(sh["x"], s.end.y), Color(1, 1, 1, 0.03), 1.0)
		"shard":
			var c: Vector2 = sh["c"] + Vector2(0, sin(t * 0.5 + sh["ph"]) * 3.0)
			var r: float = sh["r"]
			var a: float = t * 0.3 + sh["ph"]
			n.draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(a) * r, c + Vector2.from_angle(a + 2.2) * r * 0.6, c + Vector2.from_angle(a + 3.9) * r * 0.8]), Color(1, 1, 1, 0.05 + 0.04 * maxf(0.0, sin(t + sh["ph"]))))
		"mirror":
			var r := Rect2(sh["pos"], Vector2(sh["w"], sh["h"]))
			var glint := 0.1 + 0.025 * sin(t * 0.8 + sh["ph"])
			n.draw_rect(r.grow(4), col)
			n.draw_rect(r, Color(glint, glint, glint))
			# Une silhouette vide au milieu du verre : son reflet est parti
			var c := r.position + r.size * Vector2(0.5, 0.55)
			n.draw_circle(c - Vector2(0, 6), 7.0, Color.BLACK)
			n.draw_rect(Rect2(c - Vector2(7, 6), Vector2(14, 12)), Color.BLACK)
			var o: Vector2 = r.position + sh["o"]
			for p in sh["cracks"]:
				n.draw_line(o, (r.position + p).clamp(r.position, r.end), Color.BLACK, 1.0)
		"glow":
			var c: Vector2 = sh["c"] + Vector2(sin(t * 0.3 + sh["ph"]) * 6.0, sin(t * 0.5 + sh["ph"]) * 4.0)
			var dots: Array = sh["dots"]
			for j in dots.size():
				var p: Vector2 = c + dots[j] + Vector2.from_angle(t * 0.8 + j * 2.1 + sh["ph"]) * 2.0
				var a := 0.06 + 0.04 * sin(t * 1.3 + j + sh["ph"])
				n.draw_circle(p, 3.0, Color(1, 1, 1, a * 0.5))
				n.draw_circle(p, 1.2, Color(1, 1, 1, a * 1.6))
		"stained":
			# Vitrail en plein cintre : des carreaux de couleur, assombris pour rester derrière les murs
			var x: float = sh["x"]
			var w: float = sh["w"]
			var h: float = sh["h"]
			var top: float = sh["top"]
			n.draw_rect(Rect2(x - 5, top - 5, w + 10, h + 10), col)
			n.draw_circle(Vector2(x + w * 0.5, top), w * 0.5 + 5, col)
			var rows := 4
			var ph: float = sh["ph"]
			for j in rows:
				for i in 3:
					var glow := 0.16 + 0.04 * sin(t * 0.5 + ph + i + j * 1.7)
					var c := Palette.glass(sh["k"] + i + j * 2, colors) * glow
					c.a = 1.0
					n.draw_rect(Rect2(x + i * w / 3.0 + 1, top + j * h / rows + 1, w / 3.0 - 2, h / rows - 2), c)
			n.draw_circle(Vector2(x + w * 0.5, top), w * 0.5 - 1, Palette.glass(sh["k"] + 4, colors) * 0.22)
			n.draw_circle(Vector2(x + w * 0.5, top), w * 0.18, Palette.glass(sh["k"] + 2, colors) * 0.3)
		"sunray":
			var a := (0.03 + 0.015 * sin(t * 0.4 + sh["ph"])) * (0.4 + colors)
			var sun := Palette.GOLD
			var x: float = sh["x"]
			var w: float = sh["w"]
			n.draw_polygon(
				PackedVector2Array([Vector2(x, s.position.y), Vector2(x + w, s.position.y), Vector2(x + w + s.size.y * 0.35, s.end.y), Vector2(x + s.size.y * 0.3, s.end.y)]),
				PackedColorArray([Color(sun, a), Color(sun, a), Color(sun, 0), Color(sun, 0)]))
		"ivy":
			var leaf := Color(0.07, 0.07, 0.07).lerp(Color(0.1, 0.17, 0.11), colors)
			var pts := PackedVector2Array()
			for i in 8:
				var k := i / 7.0
				pts.append(Vector2(sh["x"] + sin(k * 5.0 + sh["ph"]) * 4.0 + sin(t * 0.5 + sh["ph"]) * 1.5 * k, -20.0 + k * sh["len"]))
			n.draw_polyline(pts, leaf, 2.0)
			for i in range(1, 8, 2):
				n.draw_circle(pts[i] + Vector2(3 if i % 4 == 1 else -3, 0), 2.5, leaf)
		"wisp":
			var pts := PackedVector2Array()
			for i in 10:
				var k := i / 9.0
				pts.append(Vector2(sh["x"] + sin(k * 4.0 + t * 0.9 + sh["ph"]) * 6.0 * k, s.end.y - k * sh["len"]))
			n.draw_polyline(pts, col, 3.0)


# Une goutte : elle perle au bout de la concrétion, se détache, tombe, éclabousse
# une petite flaque et y fait des ronds
const DRIP_G := 320.0


# Filet de sable : un trait pointillé qui coule par saccades, plus fort quand le temple gronde
func _sand(n: Node2D, sh: Dictionary) -> void:
	var x: float = sh["x"]
	var flow := 0.5 + 0.5 * sin(t * 0.4 + sh["ph"])
	flow = clampf(flow * 1.2 - 0.2, 0.0, 1.0) * 0.6 + rumble_k
	if flow <= 0.02:
		return
	var a := minf(flow, 1.0) * 0.28
	var length: float = sh["len"]
	var y := fposmod(t * 70.0 + sh["ph"] * 37.0, 9.0) - 20.0
	while y < length:
		var k := y / length
		n.draw_rect(Rect2(x + sin(y * 0.15 + sh["ph"]) * 0.6, y, 1, 3), Color(0.85, 0.85, 0.85, a * (1.0 - k * 0.6)))
		y += 9.0
	# Petit tas qui fume au pied du filet
	n.draw_circle(Vector2(x, length), 1.5 + flow * 1.5, Color(0.85, 0.85, 0.85, a * 0.4))


# Rafale du temple du vent : un souffle de temps en temps, les bannières claquent
var gust_player: AudioStreamPlayer
var gust_next := 0.0
var gust_k := 0.0  # 0 au calme, 1 au plus fort de la rafale
var gust_at := -100.0
const GUST_LEN := 3.0


func _gust_setup() -> void:
	gust_player = AudioStreamPlayer.new()
	gust_player.bus = "SFX"
	gust_player.stream = _gust_stream()
	gust_player.volume_db = -12.0
	add_child(gust_player)
	gust_next = rng.randf_range(5.0, 10.0)


func _gust_update() -> void:
	if gust_player == null:
		return
	if t >= gust_next:
		gust_at = t
		gust_next = t + rng.randf_range(12.0, 22.0)
		gust_player.pitch_scale = rng.randf_range(0.85, 1.15)
		gust_player.play()
	var d := t - gust_at
	gust_k = 0.0 if d > GUST_LEN else pow(sin(clampf(d / GUST_LEN, 0.0, 1.0) * PI), 2.0)


static var _gust: AudioStreamWAV


# Souffle synthétisé une seule fois : bruit filtré dont la bande monte puis redescend, qui enfle
# et retombe, avec un sifflement léger au plus fort
static func _gust_stream() -> AudioStreamWAV:
	if _gust:
		return _gust
	var rate := 22050
	var count := int(GUST_LEN * rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 23
	var lp := 0.0
	var lower := 0.0
	for i in count:
		var tt := float(i) / rate
		var k := tt / GUST_LEN
		var env := pow(sin(k * PI), 2.0)
		# La coupure suit l'enveloppe : le souffle s'éclaircit en enflant
		lp = lerpf(lp, r.randf_range(-1.0, 1.0), 0.04 + 0.16 * env)
		lower = lerpf(lower, lp, 0.03)
		var v := (lp - lower) * 2.2 * env + 0.04 * sin(TAU * (900.0 + 300.0 * env) * tt) * env * env
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0 * 0.8))
	_gust = AudioStreamWAV.new()
	_gust.format = AudioStreamWAV.FORMAT_16_BITS
	_gust.mix_rate = rate
	_gust.data = data
	return _gust


# --- Temple du temps -----------------------------------------------------------

# Métronome des blocs rythmés du niveau (TimedBlocks, posé par main), ou null : le décor suit
# alors sa propre horloge, au même tempo
var clock: Node
const PERIOD := 2.4     # mêmes valeurs que scripts/physique/TimedBlocks.cs
const PHRASE := 19.2    # huit cycles : une boucle de la musique du chapitre
const GLASS_FLIP := 1.1  # durée du demi-tour des grands sabliers
var glass_player: AudioStreamPlayer
var glass_since := 100.0  # temps depuis le dernier retournement
var glass_top0 := 0.0     # sable resté en haut juste après ce retournement
var glass_phrase := -1


func _now() -> float:
	return float(clock.T) if is_instance_valid(clock) else t


# Numéro de la demi-période en cours (une bascule des blocs entre deux numéros)
func _half_index() -> int:
	return int(floor(_now() / (PERIOD * 0.5)))


# 1 à l'instant de la bascule, s'éteint en une demi-seconde
func _switch_flash() -> float:
	return exp(-fposmod(_now(), PERIOD * 0.5) * 5.0)


# Bascules écoulées, chacune un petit cran franc avec un léger rebond
func _ticks() -> float:
	var u := fposmod(_now(), PERIOD * 0.5)
	var k := clampf(u / 0.18, 0.0, 1.0)
	var snap := 1.0 - pow(1.0 - k, 3.0) + sin(k * PI) * 0.12
	return _half_index() + snap


# Grand cadran de pierre : anneau des heures (24 crans) qui avance d'un cran à chaque bascule,
# anneau des glyphes qui tourne dans l'autre sens, une aiguille qui fait un tour par phrase
func _dial(n: Node2D, sh: Dictionary, col: Color) -> void:
	var c: Vector2 = sh["c"]
	var r: float = sh["r"]
	var dir: float = sh["dir"]
	var tk := _ticks()
	var flash := _switch_flash()
	n.draw_circle(c, r, col)
	n.draw_circle(c, r * 0.72, Color(0.06, 0.06, 0.06))
	n.draw_circle(c, r * 0.46, col)
	var line := Color(1, 1, 1, 0.07)
	n.draw_arc(c, r - 3.0, 0, TAU, 64, line, 1.0)
	n.draw_arc(c, r * 0.72, 0, TAU, 56, line, 1.0)
	n.draw_arc(c, r * 0.46, 0, TAU, 40, line, 1.0)
	# Anneau des heures
	var rot: float = sh["ph"] + dir * tk * TAU / 24.0
	for i in 24:
		var d := Vector2.from_angle(rot + TAU * i / 24.0)
		var big := i % 6 == 0
		n.draw_line(c + d * (r - (14.0 if big else 9.0)), c + d * (r - 4.0), Color(1, 1, 1, 0.1 if big else 0.06), 2.0 if big else 1.0)
	# Repère fixe en haut : il s'éclaire à chaque bascule, quand un cran passe dessous
	var mark := c + Vector2(0, -r - 4.0)
	n.draw_colored_polygon(PackedVector2Array([mark + Vector2(-5, -6), mark + Vector2(5, -6), mark + Vector2(0, 2)]),
		Color(1, 1, 1, 0.06 + 0.16 * flash))
	# Anneau des glyphes, à contresens
	var rot2: float = -sh["ph"] - dir * tk * TAU / 12.0
	for i in 12:
		var p := c + Vector2.from_angle(rot2 + TAU * i / 12.0) * r * 0.59
		var g := r * 0.05
		n.draw_polyline(PackedVector2Array([p + Vector2(-g, -g * 1.4), p + Vector2(g, -g * 1.4), p + Vector2(-g, g * 1.4),
			p + Vector2(g, g * 1.4), p + Vector2(-g, -g * 1.4)]), Color(1, 1, 1, 0.07), 1.0)
	# L'aiguille : un tour par phrase de musique
	var ha := -PI * 0.5 + dir * TAU * fposmod(_now(), PHRASE) / PHRASE
	n.draw_line(c, c + Vector2.from_angle(ha) * r * 0.86, Color(0.1, 0.1, 0.1), 3.0)
	n.draw_line(c, c + Vector2.from_angle(ha) * r * 0.86, Color(1, 1, 1, 0.05), 1.0)
	n.draw_circle(c, 5.0, Color(0.1, 0.1, 0.1))


# Grand sablier pendu à sa chaîne ; le sable met une phrase entière à passer
func _great_glass(n: Node2D, sh: Dictionary, col: Color) -> void:
	var s := _span()
	var h: float = sh["h"]
	var w := h * 0.62
	var c := Vector2(sh["x"], float(sh["y"]) + sin(t * 0.4 + sh["ph"]) * 1.5)
	if sh.get("stand", false):
		c.y = sh["y"]
	# Chaîne (sauf pour ceux qui sont posés)
	var y := s.position.y if not sh.get("stand", false) else c.y
	while y < c.y - h * 0.5 - 4.0:
		n.draw_rect(Rect2(c.x - 1.5, y, 3, 5), col)
		y += 8.0
	var flip := clampf(glass_since / GLASS_FLIP, 0.0, 1.0)
	# Pendant le demi-tour, le dessin part tête en bas (comme avant de tourner) et se redresse
	var ang := 0.0 if flip >= 1.0 else PI * smoothstep(0.0, 1.0, flip) - PI
	n.draw_set_transform(c, ang)
	var hh := h * 0.5
	# Montants et plateaux
	n.draw_rect(Rect2(-w * 0.5 - 2, -hh - 4, w + 4, 5), col)
	n.draw_rect(Rect2(-w * 0.5 - 2, hh - 1, w + 4, 5), col)
	n.draw_rect(Rect2(-w * 0.5, -hh, 3, h), col)
	n.draw_rect(Rect2(w * 0.5 - 3, -hh, 3, h), col)
	# Les deux bulbes de verre, à peine plus clairs que le fond
	var bulb := PackedVector2Array([Vector2(-w * 0.38, -hh + 1), Vector2(w * 0.38, -hh + 1), Vector2(w * 0.3, -hh * 0.45),
		Vector2(2, -2), Vector2(2, 2), Vector2(w * 0.3, hh * 0.45), Vector2(w * 0.38, hh - 1), Vector2(-w * 0.38, hh - 1),
		Vector2(-w * 0.3, hh * 0.45), Vector2(-2, 2), Vector2(-2, -2), Vector2(-w * 0.3, -hh * 0.45)])
	n.draw_colored_polygon(bulb, Color(0.09, 0.09, 0.09))
	bulb.append(bulb[0])
	n.draw_polyline(bulb, Color(1, 1, 1, 0.07), 1.0)
	# Le sable : ce qui reste en haut, ce qui s'est amassé en bas
	var top := _glass_top()
	var sand := Color(0.6, 0.6, 0.6, 0.12)
	if top > 0.01:
		var sy := -2.0 - (hh - 3.0) * sqrt(top)
		var sw := lerpf(2.0, w * 0.34, sqrt(top))
		n.draw_colored_polygon(PackedVector2Array([Vector2(-sw, sy), Vector2(sw, sy), Vector2(1.5, -2), Vector2(-1.5, -2)]), sand)
	var bottom := 1.0 - top
	if bottom > 0.01:
		var py := hh - 1.0 - (hh * 0.7) * bottom
		n.draw_colored_polygon(PackedVector2Array([Vector2(-w * 0.37, hh - 1), Vector2(w * 0.37, hh - 1), Vector2(w * 0.12, py),
			Vector2(-w * 0.12, py)]), sand)
	# Le filet qui coule, et quelques grains qui tombent dedans
	if top > 0.01 and flip >= 1.0:
		n.draw_line(Vector2(0, -1), Vector2(0, hh - 2), Color(0.7, 0.7, 0.7, 0.08), 1.0)
		for g in 3:
			var gy := fposmod(t * 40.0 + g * 9.0 + float(sh["ph"]) * 10.0, hh)
			n.draw_rect(Rect2(-0.5, gy, 1, 1), Color(0.8, 0.8, 0.8, 0.14))
	n.draw_set_transform(Vector2.ZERO)


# Contrepoids : deux familles, chacune en bas pendant son temps et remontée pendant l'autre,
# comme les blocs du premier et du second temps
func _weight(n: Node2D, sh: Dictionary, col: Color) -> void:
	var s := _span()
	var u := fposmod(_now(), PERIOD)
	var low := 1.0 if (u < PERIOD * 0.5) == (int(sh["phase"]) == 0) else 0.0
	# Arrivée sèche avec un petit rebond sur la bascule
	var k := clampf(fposmod(u, PERIOD * 0.5) / 0.22, 0.0, 1.0)
	var ease := 1.0 - pow(1.0 - k, 3.0) + sin(k * PI) * 0.1
	var pos := lerpf(1.0 - low, low, ease)
	var bottom: float = sh["len"] + pos * 16.0
	var y := s.position.y
	while y < bottom - 4.0:
		n.draw_rect(Rect2(sh["x"] - 1.0, y, 2, 4), col)
		y += 6.0
	var w: float = sh["w"]
	n.draw_rect(Rect2(sh["x"] - 2.0, bottom - 4.0, 4, 4), col)
	n.draw_rect(Rect2(sh["x"] - w * 0.5, bottom, w, w * 2.2), col)
	n.draw_rect(Rect2(sh["x"] - w * 0.5 - 1.0, bottom + w * 0.4, w + 2.0, 2), col)


func _glass_setup() -> void:
	glass_player = AudioStreamPlayer.new()
	glass_player.bus = "SFX"
	glass_player.stream = _glass_stream()
	glass_player.volume_db = -14.0
	add_child(glass_player)


# Sable resté dans le bulbe du haut (0 à 1)
func _glass_top() -> float:
	return clampf(glass_top0 - maxf(0.0, glass_since - GLASS_FLIP) / PHRASE, 0.0, 1.0)


# Les grands sabliers se retournent (aussi appelé quand le fantôme retourne les siens)
func flip_glasses(sound := true) -> void:
	if glass_player == null:
		return
	glass_top0 = 1.0 - _glass_top()
	glass_since = 0.0
	if sound:
		glass_player.pitch_scale = rng.randf_range(0.92, 1.05)
		glass_player.play()


func _glass_update(delta: float) -> void:
	if glass_player == null:
		return
	glass_since += delta
	# D'eux-mêmes au début de chaque phrase de la musique
	var phrase := int(floor(_now() / PHRASE))
	if glass_phrase < 0:
		glass_phrase = phrase
		glass_since = GLASS_FLIP
		glass_top0 = 1.0 - fposmod(_now(), PHRASE) / PHRASE
	elif phrase != glass_phrase:
		glass_phrase = phrase
		flip_glasses()


static var _glass: AudioStreamWAV


# Retournement synthétisé une seule fois : un choc de pierre grave, le grincement court du pivot,
# puis le sable qui repart et s'apaise
static func _glass_stream() -> AudioStreamWAV:
	if _glass:
		return _glass
	var rate := 22050
	var count := int(2.4 * rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var hp := 0.0
	var last := 0.0
	for i in count:
		var tt := float(i) / rate
		var v := 0.0
		# Le pivot qui grince en tournant
		if tt < 0.9:
			var e := sin(tt / 0.9 * PI) * 0.12
			v += sin(TAU * (210.0 + 40.0 * sin(tt * 9.0)) * tt + 2.0 * sin(TAU * 37.0 * tt)) * e * 0.5
		# Le choc quand il retombe en place
		var d := tt - 1.05
		if d >= 0.0:
			var ph := TAU * (55.0 * d + 50.0 / 16.0 * (1.0 - exp(-16.0 * d)))
			v += sin(ph) * exp(-d * 5.5) * 0.7 + sin(TAU * 410.0 * d) * exp(-d * 45.0) * 0.25
		# Le sable : bruit aigu en grains, qui démarre au choc et s'éteint doucement
		if d >= 0.0:
			var n := r.randf_range(-1.0, 1.0)
			hp = n - last
			last = n
			var grains := 1.0 if r.randf() < 0.35 else 0.3
			v += hp * grains * minf(d * 6.0, 1.0) * exp(-d * 1.6) * 0.16
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0 * 0.8))
	_glass = AudioStreamWAV.new()
	_glass.format = AudioStreamWAV.FORMAT_16_BITS
	_glass.mix_rate = rate
	_glass.data = data
	return _glass


# Le temple gronde : un roulement sourd de temps en temps, le sable coule plus fort
var rumble_player: AudioStreamPlayer
var rumble_next := 0.0
var rumble_k := 0.0  # 0 au calme, 1 au plus fort du grondement
var rumble_at := -100.0


func _rumble_setup() -> void:
	rumble_player = AudioStreamPlayer.new()
	rumble_player.bus = "SFX"
	rumble_player.stream = _rumble_stream()
	rumble_player.volume_db = -10.0
	add_child(rumble_player)
	rumble_next = rng.randf_range(6.0, 12.0)


func _rumble_update() -> void:
	if rumble_player == null:
		return
	if t >= rumble_next:
		rumble_at = t
		rumble_next = t + rng.randf_range(16.0, 28.0)
		rumble_player.pitch_scale = rng.randf_range(0.85, 1.1)
		rumble_player.play()
	var d := t - rumble_at
	rumble_k = 0.0 if d > 2.6 else sin(clampf(d / 2.6, 0.0, 1.0) * PI)


static var _rumble: AudioStreamWAV


# Roulement synthétisé une seule fois : bruit très grave qui enfle et retombe, avec quelques
# chocs de pierre
static func _rumble_stream() -> AudioStreamWAV:
	if _rumble:
		return _rumble
	var rate := 22050
	var count := int(2.4 * rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var low := 0.0
	var lower := 0.0
	for i in count:
		var tt := float(i) / rate
		low = lerpf(low, r.randf_range(-1.0, 1.0), 0.02)
		lower = lerpf(lower, low, 0.05)
		var env := sin(clampf(tt / 2.4, 0.0, 1.0) * PI)
		var v := lower * 6.0 * env + 0.25 * sin(TAU * 38.0 * tt) * env
		for hit in [0.55, 1.1, 1.5]:
			var dt: float = tt - hit
			if dt >= 0.0 and dt < 0.2:
				v += sin(TAU * 90.0 * dt) * exp(-dt * 30.0) * 0.25
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0 * 0.8))
	_rumble = AudioStreamWAV.new()
	_rumble.format = AudioStreamWAV.FORMAT_16_BITS
	_rumble.mix_rate = rate
	_rumble.data = data
	return _rumble


func _drip(n: Node2D, sh: Dictionary, col: Color) -> void:
	var x: float = sh["x"]
	var tip: float = sh["tip"]
	var floor_y: float = tip + sh["fall"]
	if sh["rock"].size() > 0:
		n.draw_set_transform(Vector2(x, 0))
		n.draw_colored_polygon(sh["rock"], col)
		n.draw_set_transform(Vector2.ZERO)
	n.draw_colored_polygon(PackedVector2Array([Vector2(x - 4, sh["top"]), Vector2(x + 4, sh["top"]), Vector2(x, tip)]), col)
	n.draw_line(Vector2(x - 7, floor_y), Vector2(x + 7, floor_y), Color(0.11, 0.11, 0.11), 1.0)
	var drop_col := Color(0.85, 0.85, 0.85, 0.75)
	var fall_t := sqrt(2.0 * sh["fall"] / DRIP_G)
	var swell: float = sh["period"] - fall_t
	var u := fposmod(t + sh["ph"], sh["period"])
	if u < swell:
		# La goutte grossit, puis tremble avant de lâcher
		var k := u / swell
		n.draw_circle(Vector2(x, tip + k * 1.5), 0.4 + k * 1.2, drop_col)
	else:
		var d := u - swell
		var y := tip + 1.5 + 0.5 * DRIP_G * d * d
		n.draw_line(Vector2(x, y - minf(DRIP_G * d * 0.03, 4.0)), Vector2(x, y), drop_col, 1.0)
		n.draw_circle(Vector2(x, y), 1.0, drop_col)
	# Ronds et éclaboussures de la goutte précédente
	# La goutte précédente a touché le fond au début du cycle
	var since := u
	if since < 1.4:
		for i in 2:
			var r := since * 16.0 - i * 5.0
			if r > 0.0:
				var a := 0.35 * (1.0 - since / 1.4)
				n.draw_set_transform(Vector2(x, floor_y), 0.0, Vector2(1, 0.28))
				n.draw_arc(Vector2.ZERO, r, 0, TAU, 20, Color(1, 1, 1, a), 1.0)
				n.draw_set_transform(Vector2.ZERO)
		if since < 0.35:
			for side in [-1.0, 1.0]:
				var p := Vector2(x + side * since * 22.0, floor_y - since * 30.0 + 0.5 * DRIP_G * since * since)
				n.draw_rect(Rect2(p, Vector2.ONE), drop_col)


# Le petit « plic » quand une goutte proche touche le fond : plus doux de loin,
# muet hors de l'écran
func _drip_sounds(before: float, cam_center: Vector2) -> void:
	for sh in shapes_near:
		if sh["kind"] != "drip":
			continue
		var p: float = sh["period"]
		if floorf((before + sh["ph"]) / p) == floorf((t + sh["ph"]) / p):
			continue
		var d := near.to_global(Vector2(sh["x"], sh["tip"] + sh["fall"])).distance_to(cam_center)
		if d > 220.0:
			continue
		for pl in drip_players:
			if not pl.playing:
				pl.pitch_scale = sh["pitch"]
				pl.volume_db = -12.0 - d / 220.0 * 14.0
				pl.play()
				break


# « Plic » synthétisé une seule fois : une note qui glisse vers l'aigu et s'éteint vite
static var _plip: AudioStreamWAV


func _plip_stream() -> AudioStreamWAV:
	if _plip:
		return _plip
	var rate := 22050
	var n := int(0.16 * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var k := float(i) / n
		phase += TAU * lerpf(700.0, 1700.0, sqrt(k)) / rate
		var v := sin(phase) * pow(1.0 - k, 3.0) * minf(1.0, i / 40.0) * 0.5
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	_plip = AudioStreamWAV.new()
	_plip.format = AudioStreamWAV.FORMAT_16_BITS
	_plip.mix_rate = rate
	_plip.data = data
	return _plip


# --- Particules d'ambiance ---------------------------------------------------

func _particles() -> void:
	var p := CPUParticles2D.new()
	p.position = room * 0.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = room * 0.5
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.gravity = Vector2.ZERO
	match chapter:
		"Le Seuil":
			# Un peu d'humidité qui flotte dans le jour de l'entrée
			p.amount = 18
			p.direction = Vector2(1, -0.2)
			p.spread = 60
			p.initial_velocity_min = 1
			p.initial_velocity_max = 3
			p.color = Color(1, 1, 1, 0.22)
		"Lumière et ombre":
			# Grains de lumière qui montent dans les rais
			p.amount = 40
			p.direction = Vector2.UP
			p.spread = 25
			p.initial_velocity_min = 2
			p.initial_velocity_max = 6
			p.color = Color(1, 1, 1, 0.5)
		"Profondeurs":
			# Poussière de pierre qui descend lentement de la voûte
			p.amount = 34
			p.direction = Vector2(0.15, 1)
			p.spread = 35
			p.gravity = Vector2(0, 3)
			p.initial_velocity_min = 2
			p.initial_velocity_max = 6
			p.scale_amount_min = 1.0
			p.scale_amount_max = 1.5
			p.color = Color(0.78, 0.78, 0.78, 0.35)
		"Poursuite":
			# Cendres pâles qui montent, comme aspirées vers le haut
			p.amount = 26
			p.direction = Vector2.UP
			p.spread = 15
			p.initial_velocity_min = 4
			p.initial_velocity_max = 9
			p.color = Color(0.75, 0.75, 0.75, 0.35)
		"Dernière lueur":
			# Braises de lumière qui montent vers la sortie
			p.amount = 50
			p.direction = Vector2.UP
			p.spread = 15
			p.initial_velocity_min = 6
			p.initial_velocity_max = 14
			p.color = Color(1, 1, 1, 0.6)
		"Compagnie":
			# Quelques grains clairs qui flottent sans se presser
			p.amount = 24
			p.direction = Vector2.UP
			p.spread = 180
			p.initial_velocity_min = 1
			p.initial_velocity_max = 4
			p.color = Color(1, 1, 1, 0.4)
		"Le matin":
			# Pétales et pollen de toutes les couleurs, qui descendent sans se presser
			p.amount = 36
			p.direction = Vector2(0.4, 1)
			p.spread = 30
			p.gravity = Vector2(0, 3)
			p.initial_velocity_min = 3
			p.initial_velocity_max = 8
			p.scale_amount_min = 1.0
			p.scale_amount_max = 2.0
			p.color = Color(Color.WHITE.lerp(Palette.DAWN, colors), 0.55)
			p.hue_variation_min = -0.5 * colors
			p.hue_variation_max = 0.5 * colors
		"Clocher":
			# Plumes et brins emportés par le vent
			p.amount = 30
			p.direction = Vector2(1, -0.15)
			p.spread = 20
			p.gravity = Vector2(0, 4)
			p.initial_velocity_min = 14
			p.initial_velocity_max = 30
			p.scale_amount_min = 1.0
			p.scale_amount_max = 2.0
			p.color = Color(0.85, 0.85, 0.85, 0.35)
		"Carillon":
			# Grains de sable fins qui tombent tout droit, sans hâte
			p.amount = 34
			p.direction = Vector2.DOWN
			p.spread = 4
			p.gravity = Vector2(0, 1)
			p.initial_velocity_min = 6
			p.initial_velocity_max = 11
			p.color = Color(0.78, 0.76, 0.7, 0.3)
		"Horloge":
			# Poussière de charpente qui retombe lentement
			p.amount = 30
			p.direction = Vector2.DOWN
			p.spread = 40
			p.gravity = Vector2(0, 2)
			p.initial_velocity_min = 2
			p.initial_velocity_max = 5
			p.color = Color(0.8, 0.8, 0.8, 0.35)
		_:
			return
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	p.material = mat
	add_child(p)
