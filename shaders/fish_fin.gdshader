shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 fin_color : source_color = vec4(0.8, 0.4, 0.2, 1.0);
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_strength = 0.0;
uniform float swim_speed = 2.6;
uniform float swim_amp = 0.055;
uniform float fin_glow = 0.0;

void vertex() {
	float tail_w = smoothstep(0.0, 0.62, VERTEX.x);
	float wave = sin(TIME * swim_speed - VERTEX.x * 5.5);
	VERTEX.z += wave * swim_amp * tail_w * (0.35 + 0.65 * tail_w);
	VERTEX.y += sin(TIME * swim_speed * 0.5 + VERTEX.x * 3.0) * swim_amp * 0.06;
}

void fragment() {
	vec3 c = fin_color.rgb * COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = 0.36;
	METALLIC = 0.05;
	SPECULAR = 0.55;
	// Painted fins get a gentle inner glow; luminous species glow along ray highlights.
	EMISSION = c * (0.05 + fin_glow * 0.2) + emission_color * emission_strength * fin_glow * pow(COLOR.r, 2.5) * 0.55;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
