shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.62, 0.84, 1.0, 1.0);
uniform float progress = 0.0;
uniform float thickness = 0.13;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = smoothstep(1.0 - thickness * 1.6, 1.0 - thickness * 0.6, r) * (1.0 - smoothstep(1.0 - thickness * 0.5, 1.0, r));
	float inner = smoothstep(0.25, 0.75, r) * (1.0 - smoothstep(0.6, 0.95, r)) * 0.3;
	float fade = pow(1.0 - clamp(progress, 0.0, 1.0), 1.5) * smoothstep(0.0, 0.06, progress);
	// break the ring so it looks like water, not geometry
	float ang = atan(p.y, p.x);
	float wobble = 0.72 + 0.28 * sin(ang * 7.0 + progress * 9.0 + TIME * 1.5) * sin(ang * 3.0 - progress * 4.0);
	ALBEDO = tint.rgb * 1.35;
	ALPHA = (ring + inner) * fade * wobble * tint.a;
}
