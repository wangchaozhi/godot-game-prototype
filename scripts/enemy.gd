class_name Enemy
extends CharacterBody3D

signal defeated(enemy: Enemy, score_value: int)

const SfxLibrary := preload("res://scripts/sfx.gd")

enum Kind { SLIME, GOBLIN, WISP }

const WATER_LEVEL := 0.0

var kind := Kind.SLIME
var target: Node3D
var terrain: Terrain
var score_value := 10
var max_health := 30.0
var health := 30.0
var move_speed := 3.2
var damage := 8.0
var attack_range := 1.45
var attack_cooldown := 1.2
var flying := false

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _phase := randf() * TAU
var _attack_timer := 0.0
var _attack_windup := 0.0
var _did_attack_damage := false
var _hit_flash := 0.0
var _dead := false
var _dead_timer := 0.0
var _spawn_scale := 1.0
var _audio_enabled := true
var _materials: Array[StandardMaterial3D] = []
var _base_colors: Array[Color] = []
var _parts := {}
var _hit_stream: AudioStreamWAV
var _attack_stream: AudioStreamWAV
var _death_stream: AudioStreamWAV

@onready var _collision: CollisionShape3D = $Collision
@onready var _visual: Node3D = $Visual
@onready var _health_bar: Node3D = $HealthBar


func configure(enemy_kind: int, player: Node3D, world_terrain: Terrain, level: int = 0) -> void:
	kind = enemy_kind
	target = player
	terrain = world_terrain
	_spawn_scale = 1.0 + float(level) * 0.04


func _ready() -> void:
	_audio_enabled = DisplayServer.get_name() != "headless"
	_apply_kind_stats()
	_build_model()
	_build_health_bar()
	_update_health_bar()
	_hit_stream = SfxLibrary.make_tone(580.0, 260.0, 0.11, 0.16)
	_attack_stream = SfxLibrary.make_tone(180.0, 90.0, 0.13, 0.14)
	_death_stream = SfxLibrary.make_tone(220.0, 70.0, 0.32, 0.2)


func _physics_process(delta: float) -> void:
	_phase += delta * (4.0 + move_speed * 0.6)
	if _dead:
		_update_death(delta)
		return

	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_hit_flash = maxf(_hit_flash - delta, 0.0)
	_update_material_flash()

	if target == null:
		return

	var to_target := target.global_position - global_position
	var flat_to_target := Vector3(to_target.x, 0.0, to_target.z)
	var distance := flat_to_target.length()
	var direction := flat_to_target.normalized() if distance > 0.01 else Vector3.ZERO
	var player_dead: bool = target.has_method("is_dead") and bool(target.call("is_dead"))

	if not player_dead and distance <= attack_range and _attack_timer <= 0.0:
		_begin_attack()

	if _attack_windup > 0.0:
		_update_attack(delta, distance)
	else:
		_chase(delta, direction, distance, player_dead)

	_face_direction(delta, direction)
	_update_visual_animation(delta, direction, distance)
	_update_health_bar_facing()


func is_alive() -> bool:
	return not _dead


func take_damage(amount: float, source_position: Vector3 = Vector3.ZERO) -> bool:
	if _dead:
		return false

	health = maxf(health - amount, 0.0)
	_hit_flash = 0.16
	if source_position != Vector3.ZERO:
		var knock := global_position - source_position
		knock.y = 0.0
		if knock.length_squared() > 0.001:
			knock = knock.normalized()
			velocity.x += knock.x * 5.0
			velocity.z += knock.z * 5.0
	_play_sound(_hit_stream, 0.92, 1.12)
	_update_health_bar()

	if health <= 0.0:
		_die()
		return true
	return false


func _apply_kind_stats() -> void:
	match kind:
		Kind.SLIME:
			name = "MossSlime"
			max_health = 26.0 * _spawn_scale
			move_speed = 3.0
			damage = 7.0
			attack_range = 1.35
			attack_cooldown = 1.05
			score_value = 10
			flying = false
			_set_sphere_collision(0.55)
		Kind.GOBLIN:
			name = "Goblin"
			max_health = 42.0 * _spawn_scale
			move_speed = 4.2
			damage = 12.0
			attack_range = 1.75
			attack_cooldown = 1.35
			score_value = 20
			flying = false
			_set_capsule_collision(0.36, 1.45)
		Kind.WISP:
			name = "WildWisp"
			max_health = 22.0 * _spawn_scale
			move_speed = 5.0
			damage = 6.0
			attack_range = 2.1
			attack_cooldown = 0.9
			score_value = 15
			flying = true
			_set_sphere_collision(0.42)
	health = max_health


func _chase(delta: float, direction: Vector3, distance: float, player_dead: bool) -> void:
	var desired_speed := 0.0 if player_dead or distance < attack_range * 0.75 else move_speed
	var accel := 7.0 if is_on_floor() or flying else 2.5
	velocity.x = move_toward(velocity.x, direction.x * desired_speed, accel * move_speed * delta)
	velocity.z = move_toward(velocity.z, direction.z * desired_speed, accel * move_speed * delta)

	if flying:
		var desired_y := global_position.y
		if terrain != null:
			desired_y = terrain.get_height(global_position.x, global_position.z) + 1.7 + sin(_phase * 0.8) * 0.35
		velocity.y = move_toward(velocity.y, (desired_y - global_position.y) * 3.0, 12.0 * delta)
	else:
		velocity.y -= _gravity * delta

	move_and_slide()


func _begin_attack() -> void:
	_attack_timer = attack_cooldown
	_attack_windup = 0.34
	_did_attack_damage = false
	_play_sound(_attack_stream, 0.9, 1.1)


func _update_attack(delta: float, distance: float) -> void:
	_attack_windup -= delta
	velocity.x = move_toward(velocity.x, 0.0, move_speed * 8.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, move_speed * 8.0 * delta)
	if not flying:
		velocity.y -= _gravity * delta
	move_and_slide()

	if not _did_attack_damage and _attack_windup <= 0.16:
		_did_attack_damage = true
		if target != null and distance <= attack_range + 0.45 and target.has_method("take_damage"):
			target.take_damage(damage, global_position)


func _face_direction(delta: float, direction: Vector3) -> void:
	if direction.length_squared() < 0.001:
		return
	_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-direction.x, -direction.z), 10.0 * delta)


func _update_visual_animation(_delta: float, _direction: Vector3, distance: float) -> void:
	var moving := clampf(Vector2(velocity.x, velocity.z).length() / maxf(move_speed, 0.1), 0.0, 1.0)
	var attack_alpha := clampf(_attack_windup / 0.34, 0.0, 1.0)
	var lunge := sin((1.0 - attack_alpha) * PI) * 0.32 if _attack_windup > 0.0 else 0.0
	_visual.position = Vector3(0.0, 0.0, -lunge)
	_visual.scale = _visual.scale.lerp(Vector3.ONE, 0.1)

	match kind:
		Kind.SLIME:
			var bounce := absf(sin(_phase)) * 0.12 * maxf(moving, 0.25)
			var squash := absf(sin(_phase)) * 0.22 * maxf(moving, 0.2)
			_visual.position.y += bounce
			_visual.scale = Vector3(1.0 + squash, 1.0 - squash * 0.55, 1.0 + squash)
		Kind.GOBLIN:
			var swing := sin(_phase) * 0.65 * moving
			_visual.rotation.x = lerp_angle(_visual.rotation.x, -0.08 * moving, 0.3)
			if _parts.has("left_arm"):
				_parts["left_arm"].rotation.x = swing
			if _parts.has("right_arm"):
				_parts["right_arm"].rotation.x = -swing - (0.8 if _attack_windup > 0.0 else 0.0)
			if _parts.has("left_leg"):
				_parts["left_leg"].rotation.x = -swing * 0.55
			if _parts.has("right_leg"):
				_parts["right_leg"].rotation.x = swing * 0.55
		Kind.WISP:
			_visual.position.y += sin(_phase * 1.4) * 0.18
			_visual.rotation.y += 0.03
			if _parts.has("left_wing"):
				_parts["left_wing"].rotation.z = sin(_phase * 2.8) * 0.65
			if _parts.has("right_wing"):
				_parts["right_wing"].rotation.z = -sin(_phase * 2.8) * 0.65

	if distance < attack_range + 0.5:
		_visual.scale = _visual.scale.lerp(Vector3.ONE * 1.06, 0.08)


func _update_death(delta: float) -> void:
	_dead_timer += delta
	_hit_flash = 0.0
	_update_material_flash()
	_visual.rotation.x = lerp_angle(_visual.rotation.x, -PI * 0.5, 4.0 * delta)
	_visual.scale = _visual.scale.lerp(Vector3.ONE * 0.15, 2.4 * delta)
	velocity = velocity.move_toward(Vector3.ZERO, 16.0 * delta)
	if _dead_timer > 0.9:
		queue_free()


func _die() -> void:
	if _dead:
		return
	_dead = true
	remove_from_group("enemy")
	if _collision != null:
		_collision.disabled = true
	if _health_bar != null:
		_health_bar.visible = false
	_play_sound(_death_stream, 0.88, 1.08)
	defeated.emit(self, score_value)


func _build_model() -> void:
	match kind:
		Kind.SLIME:
			_build_slime()
		Kind.GOBLIN:
			_build_goblin()
		Kind.WISP:
			_build_wisp()


func _build_slime() -> void:
	var body_mat := _new_material(Color(0.22, 0.7, 0.28), 0.45, 0.12)
	var eye_mat := _new_material(Color(0.04, 0.07, 0.05), 0.5)
	var body := SphereMesh.new()
	body.radius = 0.58
	body.height = 0.72
	body.radial_segments = 18
	body.rings = 8
	_add_mesh("Body", body, body_mat, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.48, 0.0)))

	var eye := SphereMesh.new()
	eye.radius = 0.055
	eye.height = 0.11
	_parts["left_eye"] = _add_mesh("LeftEye", eye, eye_mat, Transform3D(Basis.IDENTITY, Vector3(-0.18, 0.6, -0.5)))
	_parts["right_eye"] = _add_mesh("RightEye", eye, eye_mat, Transform3D(Basis.IDENTITY, Vector3(0.18, 0.6, -0.5)))


func _build_goblin() -> void:
	var skin := _new_material(Color(0.32, 0.68, 0.28), 0.8)
	var cloth := _new_material(Color(0.34, 0.18, 0.12), 0.9)
	var eye := _new_material(Color(0.05, 0.05, 0.04), 0.55)

	var body := CapsuleMesh.new()
	body.radius = 0.28
	body.height = 0.95
	_add_mesh("Body", body, cloth, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72, 0.0)))

	var head := SphereMesh.new()
	head.radius = 0.28
	head.height = 0.46
	_add_mesh("Head", head, skin, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.28, -0.03)))

	var limb := BoxMesh.new()
	limb.size = Vector3(0.14, 0.55, 0.14)
	_parts["left_arm"] = _add_mesh("LeftArm", limb, skin, Transform3D(Basis.IDENTITY, Vector3(-0.34, 0.8, -0.02)))
	_parts["right_arm"] = _add_mesh("RightArm", limb, skin, Transform3D(Basis.IDENTITY, Vector3(0.34, 0.8, -0.02)))
	_parts["left_leg"] = _add_mesh("LeftLeg", limb, skin, Transform3D(Basis.IDENTITY, Vector3(-0.14, 0.25, 0.02)))
	_parts["right_leg"] = _add_mesh("RightLeg", limb, skin, Transform3D(Basis.IDENTITY, Vector3(0.14, 0.25, 0.02)))

	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.035
	eye_mesh.height = 0.07
	_add_mesh("LeftEye", eye_mesh, eye, Transform3D(Basis.IDENTITY, Vector3(-0.1, 1.34, -0.27)))
	_add_mesh("RightEye", eye_mesh, eye, Transform3D(Basis.IDENTITY, Vector3(0.1, 1.34, -0.27)))


func _build_wisp() -> void:
	var core_mat := _new_material(Color(0.22, 0.62, 1.0), 0.08, 0.7)
	var wing_mat := _new_material(Color(0.55, 0.8, 1.0, 0.72), 0.2, 0.35)
	wing_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var core := SphereMesh.new()
	core.radius = 0.34
	core.height = 0.58
	core.radial_segments = 16
	core.rings = 8
	_add_mesh("Core", core, core_mat, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.0)))

	var wing := BoxMesh.new()
	wing.size = Vector3(0.1, 0.38, 0.52)
	_parts["left_wing"] = _add_mesh("LeftWing", wing, wing_mat, Transform3D(Basis(Vector3.UP, 0.25), Vector3(-0.33, 1.2, 0.03)))
	_parts["right_wing"] = _add_mesh("RightWing", wing, wing_mat, Transform3D(Basis(Vector3.UP, -0.25), Vector3(0.33, 1.2, 0.03)))


func _build_health_bar() -> void:
	var back_mat := _new_material(Color(0.06, 0.05, 0.05), 1.0)
	var fill_mat := _new_material(Color(0.9, 0.18, 0.12), 0.7)
	var back_mesh := BoxMesh.new()
	back_mesh.size = Vector3(1.1, 0.08, 0.04)
	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3(1.02, 0.06, 0.05)
	_add_mesh("Back", back_mesh, back_mat, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.85, 0.0)), _health_bar)
	_parts["health_fill"] = _add_mesh("Fill", fill_mesh, fill_mat, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.85, -0.035)), _health_bar)


func _update_health_bar() -> void:
	if not _parts.has("health_fill"):
		return
	var ratio := clampf(health / max_health, 0.0, 1.0)
	var fill: MeshInstance3D = _parts["health_fill"]
	fill.scale.x = ratio
	fill.position.x = -(1.0 - ratio) * 0.51


func _update_health_bar_facing() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _health_bar == null:
		return
	_health_bar.look_at(camera.global_position, Vector3.UP)
	_health_bar.rotate_y(PI)


func _new_material(color: Color, roughness: float, emission_energy: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emission_energy > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission_energy
	_materials.append(material)
	_base_colors.append(color)
	return material


func _add_mesh(node_name: String, mesh: Mesh, material: StandardMaterial3D, transform: Transform3D, parent: Node3D = null) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.transform = transform
	if parent == null:
		_visual.add_child(mesh_instance)
	else:
		parent.add_child(mesh_instance)
	return mesh_instance


func _update_material_flash() -> void:
	var flash := clampf(_hit_flash / 0.16, 0.0, 1.0)
	for i in _materials.size():
		_materials[i].albedo_color = _base_colors[i].lerp(Color.WHITE, flash)


func _set_sphere_collision(radius: float) -> void:
	if _collision == null:
		return
	var shape := SphereShape3D.new()
	shape.radius = radius
	_collision.shape = shape
	_collision.position = Vector3(0.0, radius, 0.0)


func _set_capsule_collision(radius: float, height: float) -> void:
	if _collision == null:
		return
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	_collision.shape = shape
	_collision.position = Vector3(0.0, height * 0.5, 0.0)


func _play_sound(stream: AudioStreamWAV, min_pitch: float, max_pitch: float) -> void:
	if not _audio_enabled:
		return
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.pitch_scale = randf_range(min_pitch, max_pitch)
	audio.volume_db = -8.0
	audio.max_distance = 32.0
	add_child(audio)
	audio.play()
	audio.finished.connect(audio.queue_free)
