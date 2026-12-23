class_name Item
extends Node2D
# Anything that is not a ship: asteroid, bolt, orb pickup, laser, mine (dropped orb).

var kind := "asteroid"
var speed := 0.0        # pixels per second, positive = down the screen
var owner_ship: Ship    # who fired or dropped it
var texture: Texture2D

const SIZES := {"asteroid": 70.0, "bolt": 46.0, "orb": 40.0, "laser": 40.0, "mine": 40.0}

func _process(delta: float) -> void:
	position.y += speed * delta
	if position.y < -100 or position.y > 900:
		queue_free()

func _draw() -> void:
	var w: float = SIZES[kind]
	if texture:
		var size := texture.get_size() * (w / maxf(texture.get_width(), texture.get_height()))
		draw_texture_rect(texture, Rect2(-size / 2, size), false)
		return
	match kind:
		"asteroid":
			draw_circle(Vector2.ZERO, w / 2, Color(0.55, 0.45, 0.38))
		"bolt":
			draw_colored_polygon(PackedVector2Array([Vector2(6, -24), Vector2(-14, 4), Vector2(0, 4), Vector2(-6, 24), Vector2(14, -4), Vector2(0, -4)]), Color.YELLOW)
		"orb":
			draw_circle(Vector2.ZERO, w / 2, Color.MEDIUM_PURPLE)
		"mine":
			draw_circle(Vector2.ZERO, w / 2, Color.MAGENTA)
		"laser":
			draw_rect(Rect2(-4, -20, 8, 40), Color.RED)
