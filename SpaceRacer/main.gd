extends Node2D
# Game rules. Drag your Kenney images into these slots in the Inspector.

@export_group("Art (optional)")
@export var player_texture: Texture2D
@export var rival_textures: Array[Texture2D] = []
@export var asteroid_texture: Texture2D
@export var bolt_texture: Texture2D
@export var orb_texture: Texture2D
@export var laser_texture: Texture2D

@export_group("Balance")
@export var race_length := 90.0           # seconds before the finish line appears
@export var level_gap := 130.0            # screen distance between levels
@export var rival_bolt_chance_early := 0.10
@export var rival_bolt_chance_late := 0.60
@export var finish_speed := 150.0

const LANES := 5
const LANE_WIDTH := 120.0
const LEFT := 60.0
const PLAYER_Y := 520.0
const SLOTS := 3

var player: Ship
var ships: Array[Ship] = []
var items: Array = []
var time_left := 0.0
var asteroid_timer := 2.0
var pickup_timer := 3.0
var over := false
var stars: Array[Vector2] = []
var hud: Node2D
var surge_timer := 6.0
var finish_y := -40.0
var finishers: Array[Ship] = []
var message: Label

func _ready() -> void:
	time_left = race_length
	for i in 60:
		stars.append(Vector2(randf() * 720, randf() * 800))
	player = add_ship(true, 2, 0, player_texture, Color.DEEP_SKY_BLUE)
	var colors := [Color.ORANGE_RED, Color.GOLD, Color.SPRING_GREEN]
	var lanes := [0, 2, 4]
	for i in 3:
		var tex: Texture2D = rival_textures[i] if i < rival_textures.size() else null
		var rival := add_ship(false, lanes[i], 2, tex, colors[i])
		rival.wobble = [-20.0, 10.0, 20.0][i]
		rival.position.y = target_y(rival)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Node2D.new()
	hud.draw.connect(draw_inventory)
	layer.add_child(hud)
	message = make_label(layer, Vector2(0, 300), 34)
	message.size = Vector2(720, 100)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func make_label(parent: Node, pos: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = pos
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func add_ship(is_player: bool, lane: int, level: int, tex: Texture2D, color: Color) -> Ship:
	var ship := Ship.new()
	ship.is_player = is_player
	ship.lane = lane
	ship.level = level
	ship.texture = tex
	ship.color = color
	ship.z_index = 1
	ship.position = Vector2(lane_x(lane), PLAYER_Y)
	add_child(ship)
	ships.append(ship)
	return ship

func lane_x(lane: int) -> float:
	return LEFT + LANE_WIDTH * lane + LANE_WIDTH / 2

# The camera follows you, so rivals move up or down relative to your level.
func target_y(ship: Ship) -> float:
	if ship.is_player:
		return PLAYER_Y
	return clampf(PLAYER_Y - (ship.level - player.level) * level_gap + ship.wobble, 90.0, 750.0)

func spawn(kind: String, pos: Vector2, speed: float, from: Ship = null) -> Item:
	var item := Item.new()
	item.kind = kind
	item.position = pos
	item.speed = speed
	item.owner_ship = from
	match kind:
		"asteroid": item.texture = asteroid_texture
		"bolt": item.texture = bolt_texture
		"orb", "mine": item.texture = orb_texture
		"laser": item.texture = laser_texture
	add_child(item)
	items.append(item)
	return item

func fire_laser(ship: Ship) -> void:
	if ship.lasers > 0:
		ship.lasers -= 1
		spawn("laser", ship.position + Vector2(0, -45), -700.0, ship)

func drop_orb(ship: Ship) -> void:
	# only allowed if someone is behind you
	var someone_behind := ships.any(func(s: Ship): return s != ship and s.bars > 0 and s.position.y > ship.position.y + 40)
	if ship.orbs > 0 and someone_behind:
		ship.orbs -= 1
		spawn("mine", ship.position + Vector2(0, 55), 260.0, ship)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if over:
		if event.keycode == KEY_ENTER:
			get_tree().reload_current_scene()
		return
	match event.keycode:
		KEY_LEFT, KEY_A: player.lane = maxi(player.lane - 1, 0)
		KEY_RIGHT, KEY_D: player.lane = mini(player.lane + 1, LANES - 1)
		KEY_SPACE: fire_laser(player)
		KEY_DOWN, KEY_S: drop_orb(player)

func _process(delta: float) -> void:
	for i in stars.size():
		stars[i].y = fmod(stars[i].y + 250 * delta, 800)
	queue_redraw()
	hud.queue_redraw()
	if over:
		return
	time_left -= delta
	spawn_things(delta)
	surge_rivals(delta)
	for ship in ships:
		if ship.bars <= 0:
			continue
		if not ship.is_player:
			think(ship, delta)
		ship.position.x = move_toward(ship.position.x, lane_x(ship.lane), 700 * delta)
		ship.position.y = move_toward(ship.position.y, target_y(ship), 160 * delta)
	check_hits()
	if player.bars <= 0:
		finish("Your ship was destroyed!")
	elif time_left <= 0:
		check_finish_line(delta)

# A lightning bolt moves a ship up one step. The leader can never be more than
# one step ahead of the next ship, so anyone can fight back.
func boost(ship: Ship) -> void:
	var best_other := 0
	for other in ships:
		if other != ship and other.bars > 0:
			best_other = maxi(best_other, other.level)
	ship.level = maxi(ship.level, mini(ship.level + 1, best_other + 1))
	ship.boost_time = 1.5

# Every few seconds, a rival that has fallen behind you gets a surge.
func surge_rivals(delta: float) -> void:
	surge_timer -= delta
	if surge_timer > 0:
		return
	surge_timer = randf_range(5.0, 8.0)
	var trailing := ships.filter(func(s: Ship): return not s.is_player and s.bars > 0 and s.level < player.level)
	if not trailing.is_empty():
		boost(trailing.pick_random())

# The line comes down from the top, so the ship in front crosses it first.
func check_finish_line(delta: float) -> void:
	finish_y += finish_speed * delta
	for ship in ships:
		if ship.bars > 0 and ship not in finishers and finish_y >= ship.position.y:
			finishers.append(ship)
			if ship == player:
				var place := finishers.size()
				finish("You win!" if place == 1 else "You finished in place %d" % place)

func spawn_things(delta: float) -> void:
	asteroid_timer -= delta
	if asteroid_timer <= 0:
		asteroid_timer = randf_range(0.8, 1.6)
		spawn("asteroid", Vector2(lane_x(randi() % LANES), -60), 300.0)
	pickup_timer -= delta
	if pickup_timer <= 0:
		pickup_timer = randf_range(2.5, 4.0)
		var kind := "bolt" if randf() < 0.65 else "orb"
		spawn(kind, Vector2(lane_x(randi() % LANES), -60), 220.0)

func think(ship: Ship, delta: float) -> void:
	ship.think_time -= delta
	if ship.think_time > 0:
		return
	ship.think_time = randf_range(0.25, 0.5)
	# 1. dodge asteroids and mines coming at this lane
	for item in items:
		if is_instance_valid(item) and item.kind in ["asteroid", "mine"] and absf(item.position.x - lane_x(ship.lane)) < 40:
			var gap: float = (ship.position.y - item.position.y) * signf(item.speed)
			if gap > 0 and gap < 220:
				var choices: Array = [ship.lane - 1, ship.lane + 1].filter(func(l): return l >= 0 and l < LANES)
				ship.lane = choices.pick_random()
				return
	# chase lightning in a neighbouring lane
	for item in items:
		if is_instance_valid(item) and item.kind == "bolt" and item.position.y < ship.position.y:
			var offset: float = item.position.x - lane_x(ship.lane)
			if absf(offset) > 40 and absf(offset) < LANE_WIDTH * 1.5:
				ship.lane += int(signf(offset))
				return
	# 2. sometimes shoot someone ahead in the same lane
	for other in ships:
		if other != ship and other.bars > 0 and other.lane == ship.lane and other.position.y < ship.position.y - 60:
			if randf() < 0.12:
				fire_laser(ship)
	# 3. drop an orb now and then
	if randf() < 0.08:
		drop_orb(ship)

func check_hits() -> void:
	for item in items.duplicate():
		if not is_instance_valid(item) or item.is_queued_for_deletion():
			items.erase(item)
			continue
		for ship in ships:
			if ship.bars <= 0 or ship == item.owner_ship:
				continue
			if absf(ship.position.x - item.position.x) > 45 or absf(ship.position.y - item.position.y) > 45:
				continue
			if not collect_or_hit(ship, item):
				continue
			items.erase(item)
			item.queue_free()
			break

# Returns true if the item is used up.
func collect_or_hit(ship: Ship, item: Item) -> bool:
	match item.kind:
		"bolt":
			if not ship.is_player:
				var chance := rival_bolt_chance_late if ship.position.y > player.position.y else rival_bolt_chance_early
				if randf() > chance:
					item.owner_ship = ship  # this rival missed it, so it flies past
					return false
			boost(ship)
		"orb":
			ship.orbs = mini(ship.orbs + 1, SLOTS)
		_:
			ship.take_hit()
	return true

# Small inventory at the top right: orbs above, lasers below.
func draw_inventory() -> void:
	for i in SLOTS:
		draw_slot(Vector2(612 + i * 36, 10), orb_texture, Color.MEDIUM_PURPLE, i < player.orbs, false)
		draw_slot(Vector2(612 + i * 36, 48), laser_texture, Color.RED, i < player.lasers, true)

func draw_slot(pos: Vector2, tex: Texture2D, color: Color, filled: bool, is_laser: bool) -> void:
	var box := Rect2(pos, Vector2(32, 32))
	hud.draw_rect(box, Color(1, 1, 1, 0.08))
	hud.draw_rect(box, Color(1, 1, 1, 0.3), false, 1.0)
	var tint := Color.WHITE if filled else Color(0.3, 0.3, 0.3, 0.6)
	var center := box.get_center()
	if tex:
		var size := tex.get_size() * (24.0 / maxf(tex.get_width(), tex.get_height()))
		hud.draw_texture_rect(tex, Rect2(center - size / 2, size), false, tint)
		return
	var shade := color if filled else Color(0.35, 0.35, 0.35)
	if is_laser:
		hud.draw_rect(Rect2(center - Vector2(3, 11), Vector2(6, 22)), shade)
	else:
		hud.draw_circle(center, 10, shade)

func finish(text: String) -> void:
	over = true
	message.text = text + "\nPress Enter to race again"
	for item in items:
		if is_instance_valid(item):
			item.set_process(false)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 720, 800), Color(0.03, 0.03, 0.1))
	for star in stars:
		draw_circle(star, 1.5, Color(1, 1, 1, 0.6))
	if time_left <= 0:
		# chequered finish line
		for i in 36:
			for row in 2:
				var c := Color.WHITE if (i + row) % 2 == 0 else Color.BLACK
				draw_rect(Rect2(i * 20, finish_y - 20 + row * 20, 20, 20), c)
