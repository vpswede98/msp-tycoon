class_name GraphicsPresets
extends RefCounted
## Low, Medium, High and Ultra. Each really changes what is rendered and what it costs.
## High is the look the garage scene was lit for. Low must still look good: it loses
## bounced light, fog and resolution, and gets a little more ambient light in return so
## the room still reads.

const NAMES: PackedStringArray = ["Low", "Medium", "High", "Ultra"]
const DEFAULT := "High"

## The choices of sharpness: how large the room is drawn, as a share of the screen's width and height.
## Under 1.0 FSR 2 makes it as large as the screen, from this picture and the ones before it. What is
## written on the screen itself is always drawn at full size.
const SHARPNESS: Dictionary[float, String] = {1.0: "Full", 0.77: "Three quarters", 0.67: "Two thirds", 0.5: "Half"}
const _SHARPNESS_OF: Dictionary[String, float] = {"Low": 0.67, "Medium": 0.77, "High": 1.0, "Ultra": 1.0}

## Whether the shading in corners is worked out at half size, by level. High does too: at 3440x1440 the
## picture is as good as the same and the card has a good deal less to do. Only Ultra has it in full.
const SSAO_HALF: Array[bool] = [true, true, true, false]

const _BASE_AMBIENT := "preset_base_ambient"
const _BASE_CASCADES := "preset_base_sdfgi_cascades"


## One line for the pause menu, saying what the preset gives up or adds.
static func describe(preset: String) -> String:
	match preset:
		"Low":
			return "No bounced light or fog. Only the most important shadows."
		"Medium":
			return "Bounced light at half size. Fewer and simpler shadows."
		"High":
			return "Bounced light, fog and soft shadows. This is how the rooms should look."
		"Ultra":
			return "Finer bounced light, the softest shadows and the smoothest edges."
	return ""


## The sharpness a preset starts with.
static func sharpness_of(preset: String) -> float:
	return _SHARPNESS_OF.get(preset, 1.0)


static func nearest_sharpness(wanted: float) -> float:
	var nearest: float = 1.0
	for size: float in SHARPNESS:
		if absf(size - wanted) < absf(nearest - wanted):
			nearest = size
	return nearest


## One line for the pause menu about a sharpness.
static func describe_sharpness(sharpness: float) -> String:
	match nearest_sharpness(sharpness):
		1.0:
			return "The room is drawn as large as your screen. The most work for the graphics card."
		0.77:
			return "Less work for the graphics card. Thin cables are a little softer."
		0.67:
			return "Runs faster. Small print is a little softer, and things that move can leave a faint trail."
	return "Runs fastest. Small print is soft, and things that move can leave a trail."


## Apply a preset to an environment and the viewport that shows it. Either may be null,
## and then that half is skipped. With no `sharpness` the preset's own is used. Returns false for a
## name that is not a preset; High is applied in that case.
static func apply(preset: String, environment: Environment, viewport: Viewport, sharpness: float = 0.0) -> bool:
	var known: bool = NAMES.has(preset)
	if not known:
		push_warning("GraphicsPresets: '%s' is not a preset. Using %s." % [preset, DEFAULT])
		preset = DEFAULT
	var level: int = NAMES.find(preset)
	_apply_environment(level, environment)
	_apply_viewport(level, viewport)
	_apply_sharpness(viewport, sharpness if sharpness > 0.0 else sharpness_of(preset))
	_apply_global(level)
	return known


static func _apply_environment(level: int, environment: Environment) -> void:
	if environment == null:
		return
	# Remember how the scene was lit, so every preset starts from the same place.
	if not environment.has_meta(_BASE_AMBIENT):
		environment.set_meta(_BASE_AMBIENT, environment.ambient_light_energy)
		environment.set_meta(_BASE_CASCADES, environment.sdfgi_cascades)
	var base_ambient: float = float(environment.get_meta(_BASE_AMBIENT))
	var base_cascades: int = int(environment.get_meta(_BASE_CASCADES))

	environment.ssao_enabled = true
	environment.glow_enabled = true
	environment.sdfgi_enabled = level >= 1
	environment.ssil_enabled = level >= 2
	environment.volumetric_fog_enabled = level >= 1
	environment.sdfgi_cascades = mini(base_cascades + 2, 8) if level == 3 else base_cascades
	# Without bounced light the walls go black, so Low fills the room with a flat light
	# the colour of the tube on the block walls. Sky light would turn it all blue.
	if level == 0:
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color("8f9488")
		environment.ambient_light_energy = 0.42
	else:
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		environment.ambient_light_energy = base_ambient


static func _apply_viewport(level: int, viewport: Viewport) -> void:
	if viewport == null:
		return
	match level:
		0:
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			viewport.positional_shadow_atlas_size = 2048
		1:
			viewport.msaa_3d = Viewport.MSAA_2X
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			viewport.positional_shadow_atlas_size = 4096
		2:
			viewport.msaa_3d = Viewport.MSAA_4X
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			viewport.positional_shadow_atlas_size = 8192
		_:
			viewport.msaa_3d = Viewport.MSAA_8X
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			viewport.positional_shadow_atlas_size = 16384


## FSR 2 smooths the edges by itself, so nothing else has to.
static func _apply_sharpness(viewport: Viewport, sharpness: float) -> void:
	if viewport == null:
		return
	if sharpness >= 1.0:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		viewport.scaling_3d_scale = 1.0
		return
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	viewport.scaling_3d_scale = sharpness
	viewport.fsr_sharpness = 0.2


## Quality settings that belong to the renderer, not to one scene.
static func _apply_global(level: int) -> void:
	LampShadows.level = level
	var shadow: Array[int] = [RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
			RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_ULTRA]
	RenderingServer.positional_soft_shadow_filter_set_quality(shadow[level] as RenderingServer.ShadowQuality)
	RenderingServer.directional_soft_shadow_filter_set_quality(shadow[level] as RenderingServer.ShadowQuality)

	var ssao: Array[int] = [RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW,
			RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH]
	RenderingServer.environment_set_ssao_quality(ssao[level] as RenderingServer.EnvironmentSSAOQuality,
			SSAO_HALF[level], 0.5, 2, 50.0, 300.0)
	var ssil: Array[int] = [RenderingServer.ENV_SSIL_QUALITY_VERY_LOW, RenderingServer.ENV_SSIL_QUALITY_LOW,
			RenderingServer.ENV_SSIL_QUALITY_MEDIUM, RenderingServer.ENV_SSIL_QUALITY_HIGH]
	RenderingServer.environment_set_ssil_quality(ssil[level] as RenderingServer.EnvironmentSSILQuality,
			level <= 2, 0.5, 4, 50.0, 300.0)

	# Bounced light: half size on Medium, more rays on Ultra.
	RenderingServer.gi_set_use_half_resolution(level <= 1)
	var rays: Array[int] = [RenderingServer.ENV_SDFGI_RAY_COUNT_8, RenderingServer.ENV_SDFGI_RAY_COUNT_8,
			RenderingServer.ENV_SDFGI_RAY_COUNT_16, RenderingServer.ENV_SDFGI_RAY_COUNT_32]
	RenderingServer.environment_set_sdfgi_ray_count(rays[level] as RenderingServer.EnvironmentSDFGIRayCount)

	# Fog: a coarser grid on Medium, a finer one on Ultra.
	var fog_size: Array[int] = [64, 48, 64, 96]
	RenderingServer.environment_set_volumetric_fog_volume_size(fog_size[level], fog_size[level])
	RenderingServer.environment_set_volumetric_fog_filter_active(level >= 2)
	RenderingServer.environment_glow_set_use_bicubic_upscale(level >= 2)
