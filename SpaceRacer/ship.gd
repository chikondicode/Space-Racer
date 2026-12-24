class_name Ship
extends Node2D
# One racer: the player or a rival.

var is_player := false
var lane := 2
var level := 0          # how far up the race you are (from lightning)
var bars := 3
var lasers := 3
var orbs := 0
var safe_time := 0.0    # short shield after being hit
var boost_time := 0.0   # flame shows while above zero
var think_time := 0.0   # rivals only: delay between decisions
var wobble := 0.0       # keeps rivals from lining up perfectly
var texture: Texture2D
var color := Color.WHITE

func take_hit() -> void:
	if safe_time > 0.0 or bars <= 0:
		return
	bars -= 1
	safe_time = 1.2
	if bars <= 0:
		hide()

func _process(delta: float) -> void:
	safe_time = maxf(safe_time - delta, 0.0)
	modulate.a = 0.4 if safe_time > 0.0 else 1.0
	boost_time = maxf(boost_time - delta, 0.0)
	queue_redraw()

func _draw() -> void:
	if boost_time > 0.0:
		draw_colored_polygon(PackedVector2Array([Vector2(-14, 30), Vector2(14, 30), Vector2(0, 80)]), Color.ORANGE)
	if texture:
		var s := 70.0 / maxf(texture.get_width(), texture.get_height())
		var size := texture.get_size() * s
		draw_texture_rect(texture, Rect2(-size / 2, size), false)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(0, -35), Vector2(28, 30), Vector2(0, 16), Vector2(-28, 30)]), color)
	# mini life bar above the ship
	for i in 3:
		var c := Color.LIME_GREEN if i < bars else Color(0.3, 0.3, 0.3)
		draw_rect(Rect2(-27 + i * 19, -52, 16, 7), c)
