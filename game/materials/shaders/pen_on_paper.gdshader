shader_type spatial;
render_mode depth_draw_never, cull_back;

// A drawing that lies on a paper. On a screen its lines are a pixel or two; on the paper they are as wide as a
// pen's, and they do not fade away when somebody looks at them from where they stand.

uniform sampler2D drawing : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float pen = 1.6;       // how much wider, in pixels of the drawing

void fragment() {
	vec2 size = vec2(textureSize(drawing, 0));
	vec2 texel = 1.0 / size;
	vec2 across = fwidth(UV) * size;
	float far = max(0.0, log2(max(max(across.x, across.y), 0.001)));
	vec4 ink = texture(drawing, UV);
	float dark = ink.a;
	for (int i = 0; i < 8; i++) {
		float turn = 0.785398 * float(i);
		dark = max(dark, texture(drawing, UV + vec2(cos(turn), sin(turn)) * texel * pen).a);
	}
	ALPHA = clamp(dark * (1.15 + 0.85 * far), 0.0, 0.92);
	ALBEDO = vec3(0.035, 0.040, 0.055);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
