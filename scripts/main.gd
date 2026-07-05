extends Node3D

const SfxLibrary := preload("res://scripts/sfx.gd")
const EnemyScene := preload("res://scenes/enemy.tscn")

const DAY_LENGTH := 480.0
const WATER_LEVEL := 0.0
const INITIAL_ENEMY_COUNT := 6
const BASE_MAX_ENEMIES := 10
const MAX_ENEMIES := 24
const SPAWN_RADIUS_MIN := 14.0
const SPAWN_RADIUS_MAX := 34.0
const ENEMY_SLIME := 0
const ENEMY_GOBLIN := 1
const ENEMY_WISP := 2
const DAY_SKY_TOP := Color(0.24, 0.45, 0.72)
const DAY_SKY_HORIZON := Color(0.65, 0.77, 0.87)
const NIGHT_SKY_TOP := Color(0.012, 0.02, 0.05)
const NIGHT_SKY_HORIZON := Color(0.04, 0.06, 0.1)
const DAY_FOG := Color(0.7, 0.78, 0.87)
const NIGHT_FOG := Color(0.02, 0.03, 0.06)
const UNDERWATER_FOG := Color(0.05, 0.18, 0.28)

var time_of_day := 10.0 / 24.0
var _daylight := 1.0
var _last_sky_daylight := -1.0
var _last_day_state := -1
var _audio_enabled := true
var _elapsed := 0.0
var _spawn_timer := 0.0
var _kills := 0
var _score := 0
var _game_over := false
var _rng := RandomNumberGenerator.new()
var _ambient_audio: AudioStreamPlayer
var _world_audio: AudioStreamPlayer
var _enemies_root: Node3D

@onready var _sun: DirectionalLight3D = $Sun
@onready var _moon: DirectionalLight3D = $Moon
@onready var _terrain: Terrain = $Terrain
@onready var _player: CharacterBody3D = $Player
@onready var _water: MeshInstance3D = $Water
@onready var _env: Environment = $WorldEnvironment.environment
@onready var _sky_mat: ProceduralSkyMaterial = _env.sky.sky_material


func _ready() -> void:
	_ensure_gameplay_input()
	_rng.randomize()
	_setup_audio()
	_enemies_root = Node3D.new()
	_enemies_root.name = "Enemies"
	add_child(_enemies_root)
	_terrain.set_player(_player)
	if _player.has_signal("died"):
		_player.died.connect(_on_player_died)
	var spawn := _find_spawn()
	_terrain.build_initial(spawn)
	_player.global_position = spawn + Vector3(0.0, 2.0, 0.0)
	_spawn_initial_enemies()


func _exit_tree() -> void:
	if _ambient_audio != null:
		_ambient_audio.stop()
		_ambient_audio.stream = null
	if _world_audio != null:
		_world_audio.stop()
		_world_audio.stream = null


func _process(delta: float) -> void:
	time_of_day = fmod(time_of_day + delta / DAY_LENGTH, 1.0)
	_update_sun()
	_update_atmosphere()
	_update_world_audio(delta)
	_update_gameplay(delta)

	var p := _player.global_position
	_water.global_position = Vector3(p.x, WATER_LEVEL, p.z)
	if p.y < WATER_LEVEL - 80.0:
		_player.global_position = Vector3(p.x, _terrain.get_height(p.x, p.z) + 3.0, p.z)
		_player.velocity = Vector3.ZERO


func get_elapsed_time() -> float:
	return _elapsed


func get_score() -> int:
	return _score


func get_kills() -> int:
	return _kills


func get_alive_enemy_count() -> int:
	if _enemies_root == null:
		return 0
	var count := 0
	for child in _enemies_root.get_children():
		if child.has_method("is_alive") and child.is_alive():
			count += 1
	return count


func is_game_over() -> bool:
	return _game_over


func _setup_audio() -> void:
	_audio_enabled = DisplayServer.get_name() != "headless"
	if not _audio_enabled:
		return

	_ambient_audio = AudioStreamPlayer.new()
	_ambient_audio.name = "AmbientAudio"
	_ambient_audio.stream = SfxLibrary.make_ambient_loop()
	_ambient_audio.volume_db = -25.0
	add_child(_ambient_audio)
	_ambient_audio.play()

	_world_audio = AudioStreamPlayer.new()
	_world_audio.name = "WorldAudio"
	_world_audio.volume_db = -13.0
	add_child(_world_audio)


func _update_gameplay(delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
		return

	if _game_over:
		return

	_elapsed += delta
	_spawn_timer -= delta
	var target_enemies := mini(MAX_ENEMIES, BASE_MAX_ENEMIES + int(_elapsed / 24.0) + int(_kills / 8.0))
	if get_alive_enemy_count() >= target_enemies or _spawn_timer > 0.0:
		return

	_spawn_enemy(_choose_enemy_kind())
	var interval := maxf(0.75, 3.0 - _elapsed * 0.018)
	_spawn_timer = interval


func _spawn_initial_enemies() -> void:
	for i in INITIAL_ENEMY_COUNT:
		_spawn_enemy(i % 3)
	_spawn_timer = 2.5


func _spawn_enemy(enemy_kind: int) -> void:
	if _enemies_root == null:
		return

	var enemy: Node = EnemyScene.instantiate()
	var level := int(_elapsed / 45.0) + int(_kills / 10.0)
	enemy.call("configure", enemy_kind, _player, _terrain, level)
	enemy.connect("defeated", Callable(self, "_on_enemy_defeated"))
	_enemies_root.add_child(enemy)

	var spawn := _find_enemy_spawn()
	var y_offset := 1.4 if enemy_kind == ENEMY_WISP else 0.15
	enemy.global_position = spawn + Vector3(0.0, y_offset, 0.0)
	enemy.call("set_home", enemy.global_position)


func _choose_enemy_kind() -> int:
	var roll := _rng.randf()
	if _elapsed < 30.0:
		return ENEMY_SLIME if roll < 0.7 else ENEMY_GOBLIN
	if _elapsed < 90.0:
		if roll < 0.45:
			return ENEMY_SLIME
		return ENEMY_GOBLIN if roll < 0.78 else ENEMY_WISP
	if roll < 0.34:
		return ENEMY_SLIME
	return ENEMY_GOBLIN if roll < 0.68 else ENEMY_WISP


func _find_enemy_spawn() -> Vector3:
	var center := _player.global_position
	for attempt in 48:
		var angle := _rng.randf() * TAU
		var distance := _rng.randf_range(SPAWN_RADIUS_MIN, SPAWN_RADIUS_MAX)
		var x := center.x + cos(angle) * distance
		var z := center.z + sin(angle) * distance
		var h := _terrain.get_height(x, z)
		if h > WATER_LEVEL + 0.8 and h < 46.0:
			return Vector3(x, h, z)

	var fallback_x := center.x + _rng.randf_range(18.0, 26.0)
	var fallback_z := center.z + _rng.randf_range(18.0, 26.0)
	return Vector3(fallback_x, _terrain.get_height(fallback_x, fallback_z), fallback_z)


func _on_enemy_defeated(_enemy: Node, score_value: int) -> void:
	_kills += 1
	_score += score_value
	_spawn_timer = minf(_spawn_timer, 0.6)


func _on_player_died() -> void:
	_game_over = true


func _ensure_gameplay_input() -> void:
	if not InputMap.has_action("restart"):
		InputMap.add_action("restart")
		var restart_key := InputEventKey.new()
		restart_key.physical_keycode = KEY_R
		InputMap.action_add_event("restart", restart_key)


func _find_spawn() -> Vector3:
	for ring in 40:
		var samples := maxi(1, ring * 6)
		for k in samples:
			var angle := TAU * float(k) / float(samples)
			var x := cos(angle) * ring * 15.0
			var z := sin(angle) * ring * 15.0
			var h := _terrain.get_height(x, z)
			if h > WATER_LEVEL + 1.5 and h < 28.0:
				return Vector3(x, h, z)
	return Vector3(0.0, _terrain.get_height(0.0, 0.0), 0.0)


func _update_sun() -> void:
	_sun.rotation = Vector3(deg_to_rad(time_of_day * 360.0 + 90.0), deg_to_rad(30.0), 0.0)
	_moon.rotation = Vector3(deg_to_rad(time_of_day * 360.0 + 270.0), deg_to_rad(-25.0), 0.0)
	_daylight = clampf(sin((time_of_day - 0.25) * TAU) * 1.4 + 0.12, 0.0, 1.0)
	_sun.light_energy = _daylight * 1.3
	_sun.light_color = Color(1.0, 0.5, 0.32).lerp(Color(1.0, 0.985, 0.94), clampf(_daylight * 2.2, 0.0, 1.0))
	_moon.light_energy = (1.0 - _daylight) * 0.22


func _update_atmosphere() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null and cam.global_position.y < WATER_LEVEL:
		_env.fog_density = 0.07
		_env.fog_light_color = UNDERWATER_FOG.darkened((1.0 - _daylight) * 0.85)
	else:
		_env.fog_density = 0.004
		_env.fog_light_color = NIGHT_FOG.lerp(DAY_FOG, _daylight)

	if absf(_daylight - _last_sky_daylight) > 0.02:
		_last_sky_daylight = _daylight
		_sky_mat.sky_top_color = NIGHT_SKY_TOP.lerp(DAY_SKY_TOP, _daylight)
		_sky_mat.sky_horizon_color = NIGHT_SKY_HORIZON.lerp(DAY_SKY_HORIZON, _daylight)
		_sky_mat.ground_horizon_color = _sky_mat.sky_horizon_color
		_sky_mat.ground_bottom_color = NIGHT_SKY_TOP.lerp(Color(0.18, 0.22, 0.25), _daylight)


func _update_world_audio(delta: float) -> void:
	if not _audio_enabled:
		return

	if _ambient_audio != null:
		var target_volume := -26.0 + (1.0 - _daylight) * 4.0
		_ambient_audio.volume_db = lerpf(_ambient_audio.volume_db, target_volume, 0.7 * delta)

	var day_state := 1 if _daylight > 0.55 else 0
	if _last_day_state == -1:
		_last_day_state = day_state
		return
	if day_state == _last_day_state:
		return

	_last_day_state = day_state
	if day_state == 1:
		_world_audio.stream = SfxLibrary.make_tone(280.0, 620.0, 0.5, 0.24)
	else:
		_world_audio.stream = SfxLibrary.make_tone(420.0, 170.0, 0.55, 0.2)
	_world_audio.pitch_scale = 1.0
	_world_audio.play()
