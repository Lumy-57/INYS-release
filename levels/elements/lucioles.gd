# Lucioles : un essaim de petites lueurs qui errent lentement dans une zone et clignotent chacune
# à son rythme. Elles brillent dans le noir (elles ne dépendent pas des lumières du niveau) et
# s'écartent doucement du fantôme quand il passe au milieu. Purement décoratives : elles ne
# touchent à rien.
@tool
extends LevelElement

## Taille de la zone où elles errent, en cases
@export var size := Vector2i(6, 4)
## Nombre de lucioles
@export_range(1, 60) var count := 8
## Couleur de leur lueur
@export var color := Color(0.85, 1.0, 0.45)
## Taille du halo : 1 = normal, 2 = deux fois plus large
@export_range(0.3, 3.0, 0.05) var glow := 1.0
## Vitesse de leur vol : 1 = lent et paisible, 2 = deux fois plus vif
@export_range(0.1, 3.0, 0.05) var speed := 1.0
## Clignotement : 0 = elles restent allumées, 1 = clignotent franchement
@export_range(0.0, 1.0, 0.05) var blink := 0.8
## Elles éclairent aussi un peu les murs autour d'elles (plus joli, un peu plus coûteux)
@export var lights := false


func element_data() -> Dictionary:
	return {"type": "lucioles", "size": size, "count": count, "color": color, "glow": glow,
		"speed": speed, "blink": blink, "lights": lights}


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var r := _zone(size)
	draw_rect(r, Color(color, 0.06))
	_dotted(r, SOFT)
	# Quelques points fixes pour montrer la couleur et la densité
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in count:
		var p := r.position + Vector2(rng.randf(), rng.randf()) * r.size
		draw_circle(p, 3.0 * glow, Color(color, 0.25))
		draw_circle(p, 1.0, color)
	_note(Vector2(2, -3), "lucioles ×%d" % count)
