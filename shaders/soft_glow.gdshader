shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.42, 0.8);
uniform float strength = 1.0;

void fragment() {
	vec2 uv = UV;
	float across = 1.0 - abs(uv.x - 0.5) * 2.0;
	float along = smoothstep(0.0, 0.08, uv.y) * (1.0 - smoothstep(0.42, 1.0, uv.y));
	float w1 = sin(uv.y * 34.0 - TIME * 1.8 + uv.x * 10.0 + sin(uv.y * 5.0 + TIME * 0.4) * 2.5);
	float w2 = sin(uv.y * 71.0 + TIME * 2.6 - uv.x * 17.0);
	float gaps = 0.55 + 0.45 * w1;
	float broken = smoothstep(0.05, 0.55, gaps * 0.65 + 0.35 * (w2 * 0.5 + 0.5));
	float alpha = pow(clamp(across, 0.0, 1.0), 1.7) * along * broken * strength;
	ALBEDO = tint.rgb * 1.15;
	ALPHA = alpha * 0.85;
}
