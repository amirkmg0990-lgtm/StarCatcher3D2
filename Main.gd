extends Node3D

const AREA_WIDTH = 7.0
const AREA_NEAR = 3.0
const AREA_FAR = -6.0
const PLAYER_SIZE = Vector3(1.8, 0.3, 1.0)
const OBJECT_SIZE = 0.65
const PLAYER_SPEED = 12.0
const FALL_SPEED_START = 3.0
const FALL_SPEED_INCREASE = 0.15
const FALL_SPEED_MAX = 12.0
const SPAWN_INTERVAL_START = 0.9
const SPAWN_INTERVAL_MIN = 0.35
const SPAWN_INTERVAL_DECREASE = 0.015
const READY_TIME = 1.5

var score = 0
var lives = 3
var elapsed = 0.0
var game_over = false
var game_started = false
var ready_timer = 0.0
var player_x = 0.0
var touch_x = -999.0
var spawn_timer = 0.0
var falling_objects: Array = []

var player: MeshInstance3D
var label_score: Label
var label_lives: Label
var label_message: Label
var splash_layer: CanvasLayer
var splash_label: Label

func _ready():
	_setup_scene()
	_setup_ui()
	randomize()

func _setup_scene():
	var cam = Camera3D.new()
	cam.position = Vector3(0, 6, 6)
	cam.look_at(Vector3(0, 0, -1))
	cam.fov = 60
	add_child(cam)
	cam.make_current()

	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	light.light_energy = 1.3
	light.shadow_enabled = true
	add_child(light)

	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.03, 0.1)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.3, 0.3, 0.5)
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)

	var floor_mi = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = Vector2(AREA_WIDTH + 2, 12)
	floor_mi.mesh = plane
	floor_mi.position = Vector3(0, 0, -1.5)
	var fmat = StandardMaterial3D.new()
	fmat.albedo_color = Color(0.12, 0.12, 0.28)
	fmat.metallic = 0.4
	fmat.roughness = 0.6
	floor_mi.material_override = fmat
	add_child(floor_mi)

	player = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = PLAYER_SIZE
	player.mesh = box
	var pmat = StandardMaterial3D.new()
	pmat.albedo_color = Color(0.95, 0.65, 0.25)
	pmat.metallic = 0.5
	pmat.roughness = 0.3
	pmat.emission_enabled = true
	pmat.emission = Color(0.3, 0.15, 0.05)
	pmat.emission_energy_multiplier = 0.5
	player.material_override = pmat
	player.position = Vector3(0, PLAYER_SIZE.y / 2.0, AREA_NEAR)
	add_child(player)

	for i in range(50):
		var star = MeshInstance3D.new()
		var sphere = SphereMesh.new()
		sphere.radius = 0.06
		sphere.height = 0.12
		star.mesh = sphere
		var smat = StandardMaterial3D.new()
		smat.albedo_color = Color(0.8, 0.85, 1.0)
		smat.emission_enabled = true
		smat.emission = Color(0.8, 0.85, 1.0)
		smat.emission_energy_multiplier = 3.0
		star.material_override = smat
		star.position = Vector3(randf_range(-10, 10), randf_range(2, 10), randf_range(-15, 5))
		add_child(star)

func _setup_ui():
	label_score = Label.new()
	label_score.position = Vector2(24, 20)
	label_score.add_theme_font_size_override("font_size", 34)
	label_score.add_theme_color_override("font_color", Color.WHITE)
	label_score.text = "Score: 0"
	add_child(label_score)

	label_lives = Label.new()
	label_lives.position = Vector2(24, 60)
	label_lives.add_theme_font_size_override("font_size", 30)
	label_lives.add_theme_color_override("font_color", Color(1, 0.4, 0.4))
	label_lives.text = "Lives: 3"
	add_child(label_lives)

	label_message = Label.new()
	label_message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_message.add_theme_font_size_override("font_size", 56)
	label_message.add_theme_color_override("font_color", Color.WHITE)
	label_message.text = ""
	add_child(label_message)

	splash_layer = CanvasLayer.new()
	add_child(splash_layer)

	var splash_bg = ColorRect.new()
	splash_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	splash_bg.color = Color(0.02, 0.02, 0.08)
	splash_layer.add_child(splash_bg)

	splash_label = Label.new()
	splash_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	splash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	splash_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	splash_label.add_theme_font_size_override("font_size", 44)
	splash_label.add_theme_color_override("font_color", Color.WHITE)
	splash_label.text = ""
	splash_layer.add_child(splash_label)

func _is_landscape() -> bool:
	var s = get_viewport().size
	return s.x > s.y

func _process(delta):
	if not game_started:
		if not _is_landscape():
			splash_label.text = "Please rotate\nyour phone\nto landscape"
			ready_timer = 0.0
		else:
			splash_label.text = "Get ready..."
			ready_timer += delta
			if ready_timer >= READY_TIME:
				_start_game()
		return

	if game_over:
		if Input.is_action_just_pressed("ui_accept"):
			_restart()
		return

	elapsed += delta

	var dir = 0.0
	if Input.is_action_pressed("ui_left"):
		dir -= 1.0
	if Input.is_action_pressed("ui_right"):
		dir += 1.0

	if touch_x > -900:
		player_x = touch_x
	else:
		player_x += dir * PLAYER_SPEED * delta

	var half_w = AREA_WIDTH / 2.0 - PLAYER_SIZE.x / 2.0
	player_x = clamp(player_x, -half_w, half_w)
	player.position.x = player_x

	spawn_timer -= delta
	if spawn_timer <= 0:
		_spawn_object()
		spawn_timer = max(SPAWN_INTERVAL_MIN, SPAWN_INTERVAL_START - elapsed * SPAWN_INTERVAL_DECREASE)

	var fall_speed = min(FALL_SPEED_START + elapsed * FALL_SPEED_INCREASE, FALL_SPEED_MAX)
	var to_remove = []
	for obj in falling_objects:
		var node = obj.node
		node.position.z += fall_speed * delta
		node.rotate_y(obj.rot_speed * delta)
		node.rotate_x(obj.rot_speed * delta * 0.7)

		if node.position.z >= AREA_NEAR - 0.5 and node.position.z <= AREA_NEAR + 0.6:
			if abs(node.position.x - player_x) < (PLAYER_SIZE.x + OBJECT_SIZE) / 2.0:
				if obj.type == "star":
					score += 10
				else:
					lives -= 1
					if lives <= 0:
						_game_over()
				to_remove.append(obj)
				continue

		if node.position.z > AREA_NEAR + 2.5:
			to_remove.append(obj)

	for obj in to_remove:
		falling_objects.erase(obj)
		obj.node.queue_free()

	label_score.text = "Score: " + str(score)
	label_lives.text = "Lives: " + str(max(lives, 0))

func _input(event):
	if not game_started or game_over:
		return
	var vp = get_viewport().size
	if vp.x <= 0:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			touch_x = (event.position.x / vp.x - 0.5) * AREA_WIDTH
		else:
			touch_x = -999.0
	elif event is InputEventScreenDrag:
		touch_x = (event.position.x / vp.x - 0.5) * AREA_WIDTH
	elif event is InputEventMouseButton:
		if event.pressed:
			touch_x = (event.position.x / vp.x - 0.5) * AREA_WIDTH
		else:
			touch_x = -999.0
	elif event is InputEventMouseMotion:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			touch_x = (event.position.x / vp.x - 0.5) * AREA_WIDTH

func _spawn_object():
	var is_star = randf() < 0.72
	var obj = MeshInstance3D.new()
	var half_w = AREA_WIDTH / 2.0 - OBJECT_SIZE
	var x = randf_range(-half_w, half_w)
	obj.position = Vector3(x, 1.0, AREA_FAR)

	if is_star:
		var sphere = SphereMesh.new()
		sphere.radius = OBJECT_SIZE / 2.0
		sphere.height = OBJECT_SIZE
		obj.mesh = sphere
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.85, 0.2)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.85, 0.2)
		mat.emission_energy_multiplier = 1.8
		mat.metallic = 0.4
		mat.roughness = 0.3
		obj.material_override = mat
	else:
		var box = BoxMesh.new()
		box.size = Vector3(OBJECT_SIZE, OBJECT_SIZE, OBJECT_SIZE)
		obj.mesh = box
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.5, 0.1, 0.1)
		mat.metallic = 0.7
		mat.roughness = 0.3
		mat.emission_enabled = true
		mat.emission = Color(0.3, 0.0, 0.0)
		mat.emission_energy_multiplier = 0.8
		obj.material_override = mat

	add_child(obj)
	falling_objects.append({
		"node": obj,
		"type": "star" if is_star else "bomb",
		"rot_speed": randf_range(1.0, 3.0)
	})

func _start_game():
	game_started = true
	splash_layer.visible = false
	label_message.text = ""
	if OS.get_name() == "Android" or OS.get_name() == "iOS":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)

func _game_over():
	game_over = true
	label_message.text = "GAME OVER\nScore: " + str(score) + "\n\nPress SPACE or click to restart"

func _restart():
	score = 0
	lives = 3
	elapsed = 0.0
	spawn_timer = 0.0
	game_over = false
	player_x = 0.0
	touch_x = -999.0
	for obj in falling_objects:
		obj.node.queue_free()
	falling_objects.clear()
	label_message.text = ""
