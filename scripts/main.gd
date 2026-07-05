extends Node3D

const SfxLibrary := preload("res://scripts/sfx.gd")

const DAY_LENGTH := 480.0
const WATER_LEVEL := 0.0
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
var _ambient_audio: AudioStreamPlayer
var _world_audio: AudioStreamPlayer

@onready var _sun: DirectionalLight3D = $Sun
@onready var _moon: DirectionalLight3D = $Moon
@onready var _terrain: Terrain = $Terrain
@onready var _player: CharacterBody3D = $Player
@onready var _water: MeshInstance3D = $Water
@onready var _env: Environment = $WorldEnvironment.environment
@onready var _sky_mat: ProceduralSkyMaterial = _env.sky.sky_material


func _ready() -> void:
	_setup_audio()
	_terrain.set_player(_player)
	var spawn := _find_spawn()
	_terrain.build_initial(spawn)
	_player.global_position = spawn + Vector3(0.0, 2.0, 0.0)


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

	var p := _player.global_position
	_water.global_position = Vector3(p.x, WATER_LEVEL, p.z)
	if p.y < WATER_LEVEL - 80.0:
		_player.global_position = Vector3(p.x, _terrain.get_height(p.x, p.z) + 3.0, p.z)
		_player.velocity = Vector3.ZERO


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
