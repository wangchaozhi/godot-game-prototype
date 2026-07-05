extends CanvasLayer
## 左上角状态栏:FPS、坐标、游戏内时间与操作提示。

@onready var _info: Label = $Info

var _player: Node3D
var _world  # main.gd(动态访问 time_of_day)


func _ready() -> void:
	_world = get_parent()
	_player = get_tree().get_first_node_in_group("player")


func _process(_delta: float) -> void:
	if _player == null:
		return
	var hours: float = _world.time_of_day * 24.0
	var p := _player.global_position
	_info.text = "FPS %d | 位置 (%.0f, %.0f, %.0f) | 时间 %02d:%02d\nWASD 移动 · Shift 冲刺 · 空格 跳跃/上浮 · 滚轮 缩放视角 · Esc 释放鼠标" % [
		Engine.get_frames_per_second(), p.x, p.y, p.z, int(hours) % 24, int(fmod(hours, 1.0) * 60.0)
	]
