extends CanvasLayer

@onready var _info: Label = $Info

var _player: Node3D
var _world
var _health_back: ColorRect
var _health_fill: ColorRect


func _ready() -> void:
	_world = get_parent()
	_player = get_tree().get_first_node_in_group("player")
	_build_health_bar()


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

	if _world.has_method("is_game_over") and _world.is_game_over():
		_info.text += "\nDEFEATED - Press R to restart"
	else:
		_info.text += "\nPosition (%.0f, %.0f, %.0f)" % [p.x, p.y, p.z]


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
