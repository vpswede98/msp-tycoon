extends "res://tests/case.gd"
## What each graphics level turns on. High is the look the rooms were lit for, so what makes that look is held
## here: a level made cheaper by taking it away would still pass every other test.


func _applied(level: String) -> Array:
	var was: int = LampShadows.level
	var environment := Environment.new()
	var view := SubViewport.new()
	GraphicsPresets.apply(level, environment, view)
	var out: Array = [environment, view.msaa_3d, view.positional_shadow_atlas_size, view.scaling_3d_scale]
	view.free()
	LampShadows.level = was
	return out


func test_high_keeps_the_look() -> void:
	var high: Array = _applied("High")
	var environment: Environment = high[0]
	equal([environment.sdfgi_enabled, environment.ssil_enabled, environment.ssao_enabled, environment.volumetric_fog_enabled, environment.glow_enabled],
			[true, true, true, true, true], "bounced light, shading in corners, fog and glow")
	equal(high[1], Viewport.MSAA_4X, "thin cables are smooth")
	# At 4096 the thin shadows in the sawmill's hall break up into grain.
	equal(high[2], 8192, "shadows stay sharp")
	equal(high[3], 1.0, "at the screen's full size")


func test_ultra_is_still_the_most() -> void:
	var ultra: Array = _applied("Ultra")
	equal([ultra[1], ultra[2]], [Viewport.MSAA_8X, 16384], "the smoothest edges and the largest shadows")
	equal(GraphicsPresets.SSAO_HALF, [true, true, true, false] as Array[bool], "only Ultra shades its corners at full size")


func test_no_level_asks_for_more_than_the_one_above() -> void:
	var before: Array = [-1, 0]
	for level: String in GraphicsPresets.NAMES:
		var now: Array = _applied(level)
		check(now[2] > before[1], "%s: a larger shadow atlas than the level below" % level)
		if level != "Low":  # Low is drawn without MSAA at all, and at two thirds
			check(now[1] >= before[0], "%s: edges at least as smooth" % level)
		before = [now[1], now[2]]
