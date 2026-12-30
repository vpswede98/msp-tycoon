// A paper that hangs on the wall. Its picture is only how light it is, from the darkest pencil to the bare
// paper, so that it takes a quarter of the memory. From across the room the lines get stronger, as those of a
// pen do: a thin line that has become half a pixel would otherwise be gone.

uniform sampler2D drawing : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white;
uniform float bare = 1.0;  // how light the paper itself is in the picture
uniform vec3 ink : source_color = vec3(0.17, 0.165, 0.16);
uniform vec3 paper : source_color = vec3(0.945, 0.929, 0.882);

void fragment() {
	vec2 across = fwidth(UV) * vec2(textureSize(drawing, 0));
	float far = clamp(log2(max(max(across.x, across.y), 1.0)), 0.0, 4.0);
	vec4 drawn = texture(drawing, UV);
	float dark = 1.0 - drawn.r / bare;
	dark = clamp(dark * (1.12 + 0.38 * far), 0.0, 1.0);
#ifdef CUT_OUT
	ALPHA = drawn.a;
	ALPHA_SCISSOR_THRESHOLD = 0.9;  // the shadow of a turned corner is no paper
#endif
	// The light of the room comes through a sheet that stands out from the wall.
	ALBEDO = mix(paper, ink, dark) * (FRONT_FACING ? 1.0 : 0.82);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
