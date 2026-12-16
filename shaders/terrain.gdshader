shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0);
uniform float brightness = 1.0;

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = noise2(wpos.xz * 0.55) * 0.5 + noise2(wpos.xz * 2.3 + 3.0) * 0.3 + noise2(wpos.xz * 9.0) * 0.2;
	vec3 c = COLOR.rgb * tint.rgb * brightness * (0.72 + 0.56 * n);
	ALBEDO = c;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
	SPECULAR = 0.12;
}
