extends CanvasLayer

@onready var _info: Label = $Info

var _player: Node3D
var _world
var _health_back: ColorRect
var _health_fill: ColorRect
var _death_overlay: ColorRect
var _death_panel: PanelContainer
var _death_stats: Label
var _death_visible := false


func _ready() -> void:
	_world = get_parent()
	_player = get_tree().get_first_node_in_group("player")
	_build_health_bar()
	_build_death_menu()


func _process(_delta: float) -> void:
	if _player == null:
		return

	var hours: float = float(_world.get("time_of_day")) * 24.0
	var p := _player.global_position
	var health := float(_player.get("health"))
	var health_ratio := 0.0
	var elapsed := 0.0
	var kills := 0
	var score := 0
	var enemies := 0
	if _player.has_method("get_health_ratio"):
		health_ratio = float(_player.call("get_health_ratio"))
	if _world.has_method("get_elapsed_time"):
		elapsed = float(_world.call("get_elapsed_time"))
	if _world.has_method("get_kills"):
		kills = int(_world.call("get_kills"))
	if _world.has_method("get_score"):
		score = int(_world.call("get_score"))
	if _world.has_method("get_alive_enemy_count"):
		enemies = int(_world.call("get_alive_enemy_count"))
	var minutes := int(elapsed / 60.0)
	var seconds := int(fmod(elapsed, 60.0))
	var game_over: bool = _world.has_method("is_game_over") and bool(_world.call("is_game_over"))

	if _health_fill != null:
		_health_fill.size.x = 260.0 * health_ratio
		_health_fill.color = Color(0.86, 0.16, 0.12).lerp(Color(0.22, 0.82, 0.28), health_ratio)

	_info.text = "HP %03d | Kills %d | Score %d | Enemies %d | Survive %02d:%02d | Time %02d:%02d\nWASD Move | LMB/J Attack | Shift Sprint | Space Jump/Swim Up | Mouse Wheel Zoom | Esc Mouse | R Restart" % [
		int(health),
		kills,
		score,
		enemies,
		minutes,
		seconds,
		int(hours) % 24,
		int(fmod(hours, 1.0) * 60.0),
	]

	if game_over:
		_info.text += "\nDEFEATED - Use the menu or press R to restart"
	else:
		_info.text += "\nPosition (%.0f, %.0f, %.0f)" % [p.x, p.y, p.z]

	_update_death_menu(game_over, kills, score, minutes, seconds)


func _build_health_bar() -> void:
	_health_back = ColorRect.new()
	_health_back.name = "HealthBack"
	_health_back.position = Vector2(12.0, 58.0)
	_health_back.size = Vector2(268.0, 18.0)
	_health_back.color = Color(0.03, 0.025, 0.025, 0.86)
	add_child(_health_back)

	_health_fill = ColorRect.new()
	_health_fill.name = "HealthFill"
	_health_fill.position = Vector2(16.0, 62.0)
	_health_fill.size = Vector2(260.0, 10.0)
	_health_fill.color = Color(0.22, 0.82, 0.28, 0.95)
	add_child(_health_fill)


func _build_death_menu() -> void:
	_death_overlay = ColorRect.new()
	_death_overlay.name = "DeathOverlay"
	_death_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_overlay.color = Color(0.0, 0.0, 0.0, 0.58)
	_death_overlay.visible = false
	add_child(_death_overlay)

	_death_panel = PanelContainer.new()
	_death_panel.name = "DeathMenu"
	_death_panel.set_anchors_preset(Control.PRESET_CENTER)
	_death_panel.offset_left = -190.0
	_death_panel.offset_top = -116.0
	_death_panel.offset_right = 190.0
	_death_panel.offset_bottom = 116.0
	_death_panel.visible = false
	add_child(_death_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	_death_panel.add_child(margin)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	var title := Label.new()
	title.text = "DEFEATED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)

	_death_stats = Label.new()
	_death_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_stats.add_theme_font_size_override("font_size", 16)
	box.add_child(_death_stats)

	var restart := Button.new()
	restart.text = "Restart (R)"
	restart.custom_minimum_size = Vector2(220.0, 36.0)
	restart.pressed.connect(_restart_game)
	box.add_child(restart)

	var quit := Button.new()
	quit.text = "Quit"
	quit.custom_minimum_size = Vector2(220.0, 36.0)
	quit.pressed.connect(_quit_game)
	box.add_child(quit)


func _update_death_menu(game_over: bool, kills: int, score: int, minutes: int, seconds: int) -> void:
	if _death_overlay == null or _death_panel == null:
		return
	if _death_visible == game_over:
		if game_over and _death_stats != null:
			_death_stats.text = "Score %d  |  Kills %d  |  Survived %02d:%02d" % [score, kills, minutes, seconds]
		return

	_death_visible = game_over
	_death_overlay.visible = game_over
	_death_panel.visible = game_over
	if game_over:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_death_stats.text = "Score %d  |  Kills %d  |  Survived %02d:%02d" % [score, kills, minutes, seconds]


func _restart_game() -> void:
	get_tree().reload_current_scene()


func _quit_game() -> void:
	get_tree().quit()
