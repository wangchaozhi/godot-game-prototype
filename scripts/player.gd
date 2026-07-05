extends CharacterBody3D

const SfxLibrary := preload("res://scripts/sfx.gd")

const WALK_SPEED := 6.0
const SPRINT_SPEED := 11.0
const JUMP_VELOCITY := 5.5
const SWIM_SPEED := 4.0
const MOUSE_SENSITIVITY := 0.0025
const WATER_LEVEL := 0.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _visual_phase := 0.0
var _move_blend := 0.0
var _step_timer := 0.0
var _air_time := 0.0
var _land_animation_time := 0.0
var _was_swimming := false
var _visual_base_position := Vector3.ZERO
var _pivot_base_position := Vector3.ZERO
var _animation_player: AnimationPlayer
var _current_animation := ""
var _step_streams: Array = []
var _jump_stream: AudioStreamWAV
var _land_stream: AudioStreamWAV
var _splash_stream: AudioStreamWAV

@onready var _pivot: Node3D = $CameraPivot
@onready var _arm: SpringArm3D = $CameraPivot/SpringArm
@onready var _camera: Camera3D = $CameraPivot/SpringArm/Camera
@onready var _visual: Node3D = $Visual
@onready var _step_audio: AudioStreamPlayer3D = $StepAudio
@onready var _action_audio: AudioStreamPlayer3D = $ActionAudio


func _ready() -> void:
	_pivot.rotation.x = -0.35
	_visual_base_position = _visual.position
	_pivot_base_position = _pivot.position
	_animation_player = _find_animation_player(_visual)
	_setup_animation_loops()
	_play_animation(["Idle"], 0.0)
	_step_streams = [
		SfxLibrary.make_footstep(0),
		SfxLibrary.make_footstep(1),
		SfxLibrary.make_footstep(2),
	]
	_jump_stream = SfxLibrary.make_tone(210.0, 360.0, 0.13, 0.26)
	_land_stream = SfxLibrary.make_land()
	_splash_stream = SfxLibrary.make_splash()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	if _step_audio != null:
		_step_audio.stop()
		_step_audio.stream = null
	if _action_audio != null:
		_action_audio.stop()
		_action_audio.stream = null
	_step_streams.clear()
	_jump_stream = null
	_land_stream = null
	_splash_stream = null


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

	var was_on_floor := is_on_floor()
	var swimming := global_position.y + 0.8 < WATER_LEVEL
	var was_swimming := _was_swimming
	var sprinting := Input.is_action_pressed("sprint") and not swimming
	var speed := SWIM_SPEED if swimming else (SPRINT_SPEED if sprinting else WALK_SPEED)
	var jumped := false

	if swimming:
		velocity.y = move_toward(velocity.y, -0.8, 8.0 * delta)
		if Input.is_action_pressed("jump"):
			velocity.y = SWIM_SPEED
	else:
		velocity.y -= _gravity * delta
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = JUMP_VELOCITY
			jumped = true

	var accel := 10.0 if (is_on_floor() or swimming) else 2.5
	velocity.x = move_toward(velocity.x, wish.x * speed, accel * speed * delta)
	velocity.z = move_toward(velocity.z, wish.z * speed, accel * speed * delta)
	move_and_slide()

	var now_swimming := global_position.y + 0.8 < WATER_LEVEL
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	_update_air_audio(delta, was_on_floor, now_swimming, was_swimming, jumped)
	_update_step_audio(delta, horizontal_speed, sprinting, now_swimming)
	_update_visuals(delta, move, wish, horizontal_speed, sprinting, now_swimming)
	_update_character_animation(delta, horizontal_speed, sprinting, now_swimming, jumped)
	_was_swimming = now_swimming

	var target_fov := 84.0 if (sprinting and move != Vector2.ZERO) else 75.0
	_camera.fov = lerpf(_camera.fov, target_fov, 6.0 * delta)


func _update_air_audio(delta: float, was_on_floor: bool, swimming: bool, was_swimming: bool, jumped: bool) -> void:
	if jumped:
		_play_action(_jump_stream, 0.96, 1.04)

	if swimming and not was_swimming:
		_play_action(_splash_stream, 0.9, 1.1)

	if not is_on_floor() and not swimming:
		_air_time += delta
		return

	if not was_on_floor and is_on_floor() and _air_time > 0.08:
		_play_action(_land_stream, 0.92, 1.05)
		_land_animation_time = 0.22
	_air_time = 0.0


func _update_step_audio(delta: float, horizontal_speed: float, sprinting: bool, swimming: bool) -> void:
	if swimming or not is_on_floor() or horizontal_speed < 1.0:
		_step_timer = minf(_step_timer, 0.08)
		return

	_step_timer -= delta
	if _step_timer > 0.0:
		return

	var stream: AudioStreamWAV = _step_streams[randi() % _step_streams.size()]
	_step_audio.stream = stream
	_step_audio.pitch_scale = randf_range(0.9, 1.1) * (1.08 if sprinting else 1.0)
	_step_audio.play()
	_step_timer = 0.34 if sprinting else 0.48


func _update_visuals(delta: float, move: Vector2, wish: Vector3, horizontal_speed: float, sprinting: bool, swimming: bool) -> void:
	var target_blend := clampf(horizontal_speed / SPRINT_SPEED, 0.0, 1.0)
	if swimming:
		target_blend *= 0.55
	_move_blend = lerpf(_move_blend, target_blend, 8.0 * delta)

	var gait_speed := 13.0 if sprinting else 9.0
	if swimming:
		gait_speed = 4.6
	_visual_phase += delta * gait_speed * maxf(_move_blend, 0.05)

	var bounce := sin(_visual_phase) * (0.08 if not swimming else 0.04) * _move_blend
	_visual.position = _visual_base_position + Vector3(0.0, bounce, 0.0)

	if wish.length_squared() > 0.001:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-wish.x, -wish.z), 12.0 * delta)
	_visual.rotation.z = lerp_angle(_visual.rotation.z, -move.x * 0.05 * _move_blend, 7.0 * delta)

	var pivot_position := _pivot.position
	pivot_position.y = _pivot_base_position.y + sin(_visual_phase * 2.0) * 0.025 * _move_blend
	_pivot.position = pivot_position


func _update_character_animation(delta: float, horizontal_speed: float, sprinting: bool, swimming: bool, jumped: bool) -> void:
	if _animation_player == null:
		return

	if jumped:
		_land_animation_time = 0.0
		_play_animation(["Jump_Start"], 0.08)
		return

	if _land_animation_time > 0.0:
		_land_animation_time -= delta
		_play_animation(["Jump_Land"], 0.08)
		return

	if swimming:
		if horizontal_speed > 0.8:
			_play_animation(["Walking_C", "Walking_A", "Jump_Idle"], 0.18, 0.65)
		else:
			_play_animation(["Jump_Idle", "Idle"], 0.18)
		return

	if not is_on_floor():
		if velocity.y > 0.2:
			_play_animation(["Jump_Idle", "Jump_Start"], 0.12)
		else:
			_play_animation(["Jump_Idle"], 0.12)
		return

	if horizontal_speed > 1.0:
		if sprinting:
			_play_animation(["Running_A", "Running_B"], 0.14, clampf(horizontal_speed / SPRINT_SPEED, 0.8, 1.2))
		else:
			_play_animation(["Walking_A", "Walking_B", "Walking_C"], 0.14, clampf(horizontal_speed / WALK_SPEED, 0.75, 1.15))
		return

	_play_animation(["Idle", "Unarmed_Idle"], 0.18)


func _setup_animation_loops() -> void:
	if _animation_player == null:
		return

	for animation_name in _animation_player.get_animation_list():
		var animation := _animation_player.get_animation(animation_name)
		if animation == null:
			continue

		var lower_name := animation_name.to_lower()
		if (
			lower_name.contains("idle")
			or lower_name.contains("walking")
			or lower_name.contains("running")
			or lower_name.contains("blocking")
			or lower_name.contains("shooting")
			or lower_name.contains("spellcasting")
		):
			animation.loop_mode = Animation.LOOP_LINEAR


func _play_animation(candidates: Array[String], blend: float = 0.12, speed: float = 1.0) -> void:
	if _animation_player == null:
		return

	var animation_name := _resolve_animation(candidates)
	if animation_name.is_empty():
		return

	_animation_player.speed_scale = speed
	if _current_animation == animation_name and _animation_player.is_playing():
		return

	_current_animation = animation_name
	_animation_player.play(animation_name, blend)


func _resolve_animation(candidates: Array[String]) -> String:
	if _animation_player == null:
		return ""

	var available := _animation_player.get_animation_list()
	for candidate in candidates:
		if _animation_player.has_animation(candidate):
			return candidate

		var target := candidate.to_lower()
		for animation_name in available:
			if animation_name.to_lower() == target:
				return animation_name

		for animation_name in available:
			if animation_name.to_lower().contains(target):
				return animation_name

	return ""


func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root

	for child in root.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found

	return null


func _play_action(stream: AudioStreamWAV, min_pitch: float, max_pitch: float) -> void:
	_action_audio.stream = stream
	_action_audio.pitch_scale = randf_range(min_pitch, max_pitch)
	_action_audio.play()
