extends Node3D
## 世界总控:出生点选择、昼夜循环、天空/雾颜色、水面跟随与坠落保护。

const DAY_LENGTH := 480.0              # 一整天对应的现实秒数
const WATER_LEVEL := 0.0               # 与 terrain.gd / player.gd 保持一致

const DAY_SKY_TOP := Color(0.24, 0.45, 0.72)
const DAY_SKY_HORIZON := Color(0.65, 0.77, 0.87)
const NIGHT_SKY_TOP := Color(0.012, 0.02, 0.05)
const NIGHT_SKY_HORIZON := Color(0.04, 0.06, 0.1)
const DAY_FOG := Color(0.7, 0.78, 0.87)
const NIGHT_FOG := Color(0.02, 0.03, 0.06)
const UNDERWATER_FOG := Color(0.05, 0.18, 0.28)

var time_of_day := 10.0 / 24.0         # 一天中的比例,0 = 午夜,从上午 10 点开局

var _daylight := 1.0
var _last_sky_daylight := -1.0

@onready var _sun: DirectionalLight3D = $Sun
@onready var _moon: DirectionalLight3D = $Moon
@onready var _terrain: Terrain = $Terrain
@onready var _player: CharacterBody3D = $Player
@onready var _water: MeshInstance3D = $Water
@onready var _env: Environment = $WorldEnvironment.environment
@onready var _sky_mat: ProceduralSkyMaterial = _env.sky.sky_material


func _ready() -> void:
	_terrain.set_player(_player)
	var spawn := _find_spawn()
	_terrain.build_initial(spawn)
	_player.global_position = spawn + Vector3(0.0, 2.0, 0.0)


func _process(delta: float) -> void:
	time_of_day = fmod(time_of_day + delta / DAY_LENGTH, 1.0)
	_update_sun()
	_update_atmosphere()

	var p := _player.global_position
	_water.global_position = Vector3(p.x, WATER_LEVEL, p.z)
	if p.y < WATER_LEVEL - 80.0:  # 区块尚未加载时坠落的保底
		_player.global_position = Vector3(p.x, _terrain.get_height(p.x, p.z) + 3.0, p.z)
		_player.velocity = Vector3.ZERO


## 从原点螺旋向外找第一块高于水面、不太陡峭的陆地作为出生点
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
	# 太阳绕 X 轴随时间旋转:0.5(正午)时垂直向下照射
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
	# 天空颜色只在亮度变化明显时更新,避免每帧重算辐照度
	if absf(_daylight - _last_sky_daylight) > 0.02:
		_last_sky_daylight = _daylight
		_sky_mat.sky_top_color = NIGHT_SKY_TOP.lerp(DAY_SKY_TOP, _daylight)
		_sky_mat.sky_horizon_color = NIGHT_SKY_HORIZON.lerp(DAY_SKY_HORIZON, _daylight)
		_sky_mat.ground_horizon_color = _sky_mat.sky_horizon_color
		_sky_mat.ground_bottom_color = NIGHT_SKY_TOP.lerp(Color(0.18, 0.22, 0.25), _daylight)
