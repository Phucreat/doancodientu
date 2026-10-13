# weather_system.gd
# Điều khiển thời tiết nhẹ, tối ưu cho map procedural và có thể đổi khi chạy.
class_name WeatherSystem
extends Node3D

var world_environment: WorldEnvironment
var sun: DirectionalLight3D
var player: Node3D
var mode := "clear"
var rain: GPUParticles3D
var road_material: ShaderMaterial
var road_wetness := 0.0

func setup(env_node: WorldEnvironment, sun_node: DirectionalLight3D, player_node: Node3D, weather_mode: String) -> void:
	world_environment = env_node
	# Keep the track's cached sky: cloning Sky leaks radiance textures on 4.3 Compatibility teardown.
	sun = sun_node
	player = player_node
	road_material = get_parent().get_meta("asphalt_material") if get_parent().has_meta("asphalt_material") else null
	_build_rain()
	set_weather(weather_mode)

func set_player(player_node: Node3D) -> void:
	player = player_node

func set_weather(weather_mode: String) -> void:
	mode = weather_mode
	if world_environment == null or world_environment.environment == null:
		return
	var env := world_environment.environment
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sky_mat: ProceduralSkyMaterial = env.sky.sky_material
		sky_mat.sky_top_color = Color(0.065, 0.24, 0.52)
		sky_mat.sky_horizon_color = Color(0.67, 0.77, 0.86)
		sky_mat.ground_horizon_color = Color(0.56, 0.65, 0.69)
		sky_mat.sun_angle_max = 1.5
	env.fog_enabled = true
	env.fog_density = 0.00055
	env.fog_light_color = Color(0.67, 0.77, 0.86)
	env.background_energy_multiplier = 1.0
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.02
	env.adjustment_saturation = 1.08
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.glow_enabled = false
	var renderer: String = ProjectSettings.get_setting("rendering/renderer/rendering_method", "gl_compatibility")
	var arguments := OS.get_cmdline_args()
	var renderer_argument := arguments.find("--rendering-method")
	if renderer_argument >= 0 and renderer_argument + 1 < arguments.size():
		renderer = arguments[renderer_argument + 1]
	var forward_plus := renderer == "forward_plus" and RenderingServer.get_rendering_device() != null
	env.glow_enabled = forward_plus
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.ssao_enabled = forward_plus
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.1
	env.ssr_enabled = forward_plus
	env.ssr_max_steps = 32
	if sun:
		sun.rotation_degrees = Vector3(-26, -32, 0)
		sun.light_energy = 1.35
		sun.light_color = Color(1.0, 0.88, 0.70)
		sun.directional_shadow_max_distance = 180.0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_blend_splits = true
	if rain:
		rain.emitting = false

	match mode:
		"rain":
			env.fog_density = 0.0035
			env.fog_light_color = Color(0.42, 0.50, 0.60)
			env.background_energy_multiplier = 0.56
			env.ambient_light_energy = 0.72
			if sun:
				sun.light_energy = 0.55
				sun.light_color = Color(0.62, 0.72, 0.84)
			if rain:
				rain.emitting = true
		"fog":
			env.fog_density = 0.012
			env.fog_light_color = Color(0.72, 0.76, 0.78)
			env.background_energy_multiplier = 0.70
			if sun:
				sun.light_energy = 0.72
		"night":
			env.fog_density = 0.002
			env.fog_light_color = Color(0.05, 0.09, 0.18)
			env.background_energy_multiplier = 0.08
			env.ambient_light_energy = 0.22
			if sun:
				sun.light_energy = 0.12
				sun.light_color = Color(0.25, 0.38, 0.65)
	# The sky must match the weather, since it also supplies paint/glass reflections.
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sky_material: ProceduralSkyMaterial = env.sky.sky_material
		if mode == "rain" or mode == "fog":
			sky_material.sky_top_color = Color(0.29, 0.35, 0.42)
			sky_material.sky_horizon_color = env.fog_light_color
		elif mode == "night":
			sky_material.sky_top_color = Color(0.008, 0.015, 0.04)
			sky_material.sky_horizon_color = Color(0.04, 0.07, 0.13)
		sky_material.ground_horizon_color = sky_material.sky_horizon_color
		sky_material.ground_bottom_color = Color(0.08, 0.09, 0.1)

func _process(delta: float) -> void:
	road_wetness = move_toward(road_wetness, 1.0 if mode == "rain" else 0.0, delta * 0.2)
	if road_material:
		road_material.set_shader_parameter("wetness", road_wetness)
	if rain and player:
		rain.global_position = player.global_position + Vector3(0, 14, 0)

func _build_rain() -> void:
	rain = GPUParticles3D.new()
	rain.name = "LocalRain"
	rain.amount = 900
	rain.lifetime = 1.1
	rain.visibility_aabb = AABB(Vector3(-28, -28, -28), Vector3(56, 56, 56))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(24, 1, 24)
	process.direction = Vector3(0, -1, 0)
	process.spread = 5.0
	process.initial_velocity_min = 24.0
	process.initial_velocity_max = 34.0
	process.gravity = Vector3(0, -18, 0)
	rain.process_material = process
	var streak := BoxMesh.new()
	streak.size = Vector3(0.014, 0.75, 0.014)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.55, 0.75, 1.0, 0.46)
	streak.material = mat
	rain.draw_pass_1 = streak
	rain.emitting = false
	add_child(rain)
