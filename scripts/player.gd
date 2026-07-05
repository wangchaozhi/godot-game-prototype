extends CharacterBody3D
## 第三人称控制器:行走、冲刺、跳跃、简易游泳与鼠标视角。

const WALK_SPEED := 6.0
const SPRINT_SPEED := 11.0
const JUMP_VELOCITY := 5.5
const SWIM_SPEED := 4.0
const MOUSE_SENSITIVITY := 0.0025
const WATER_LEVEL := 0.0               # 与 terrain.gd / main.gd 保持一致

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var _pivot: Node3D = $CameraPivot
@onready var _arm: SpringArm3D = $CameraPivot/SpringArm
@onready var _camera: Camera3D = $CameraPivot/SpringArm/Camera


func _ready() -> void:
	_pivot.rotation.x = -0.35
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_pivot.rotation.y -= event.relative.x * MOUSE_SENSITIVITY
		_pivot.rotation.x = clampf(_pivot.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -1.25, 0.7)
	elif event.is_action_pressed("toggle_mouse"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			MOUSE_BUTTON_WHEEL_UP:
				_arm.spring_length = clampf(_arm.spring_length - 0.6, 1.5, 10.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				_arm.spring_length = clampf(_arm.spring_length + 0.6, 1.5, 10.0)


func _physics_process(delta: float) -> void:
	var move := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := Vector3.ZERO
	if move != Vector2.ZERO:
		wish = (Basis(Vector3.UP, _pivot.rotation.y) * Vector3(move.x, 0.0, move.y)).normalized()

	# 脚部(角色原点)没入水面以下一定深度即进入游泳状态
	var swimming := global_position.y + 0.8 < WATER_LEVEL
	var sprinting := Input.is_action_pressed("sprint") and not swimming
	var speed := SWIM_SPEED if swimming else (SPRINT_SPEED if sprinting else WALK_SPEED)

	if swimming:
		velocity.y = move_toward(velocity.y, -0.8, 8.0 * delta)  # 缓慢下沉
		if Input.is_action_pressed("jump"):
			velocity.y = SWIM_SPEED                              # 按住空格上浮
	else:
		velocity.y -= _gravity * delta
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = JUMP_VELOCITY

	var accel := 10.0 if (is_on_floor() or swimming) else 2.5
	velocity.x = move_toward(velocity.x, wish.x * speed, accel * speed * delta)
	velocity.z = move_toward(velocity.z, wish.z * speed, accel * speed * delta)
	move_and_slide()

	var target_fov := 84.0 if (sprinting and move != Vector2.ZERO) else 75.0
	_camera.fov = lerpf(_camera.fov, target_fov, 6.0 * delta)
