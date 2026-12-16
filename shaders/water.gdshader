shader_type spatial;
render_mode specular_schlick_ggx, cull_back, depth_draw_opaque;

uniform vec3 deep_color : source_color = vec3(0.015, 0.06, 0.12);
uniform vec3 shallow_color : source_color = vec3(0.047, 0.19, 0.25);
uniform vec3 sky_color : source_color = vec3(0.12, 0.24, 0.4);
uniform vec3 moon_dir = vec3(0.0, 0.3, -1.0);
uniform vec3 moon_color : source_color = vec3(0.86, 0.92, 1.0);
uniform vec3 aurora_color : source_color = vec3(0.2, 0.8, 0.6);
uniform float aurora_tint = 0.0;
uniform float wave_height = 0.09;
uniform float wave_speed = 0.8;
uniform float detail_normal = 0.4;
uniform float roughness = 0.1;
uniform float moon_glitter = 1.0;
uniform float flash = 0.0;
// 1.0 = full detail (high / medium), 0.0 = simplified water for the low preset.
uniform float effect_quality = 1.0;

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

float swell(vec2 p, float t) {
	return sin(p.x * 0.31 + t * 0.85) * 0.42
		+ sin(p.y * 0.27 - t * 0.70) * 0.38
		+ sin((p.x + p.y) * 0.53 + t * 1.25) * 0.20;
}

float ripples(vec2 p, float t) {
	float h = 0.0;
	h += sin(p.x * 1.3 + p.y * 0.6 + t * 1.8) * 0.25;
	h += sin(p.y * 1.7 - p.x * 0.4 - t * 1.45) * 0.22;
	h += sin((p.x - p.y) * 2.6 + t * 2.3) * 0.12;
	h += sin((p.x * 0.7 + p.y * 2.9) - t * 2.8) * 0.08;
	return h;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = swell(wp.xz, TIME * wave_speed) * wave_height;
	VERTEX.y += h;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME * wave_speed;
	float tt = t * 1.65;
	float e = 0.09;

	// Low preset: one cheap swell, no ripple noise, no glitter layers.
	if (effect_quality < 0.5) {
		float e2 = 0.22;
		float l0 = swell(p, t);
		float lx = swell(p + vec2(e2, 0.0), t);
		float lz = swell(p + vec2(0.0, e2), t);
		vec3 wn_low = normalize(vec3((l0 - lx) / e2 * detail_normal, 1.0, (l0 - lz) / e2 * detail_normal));
		vec3 view_low = normalize(CAMERA_POSITION_WORLD - wpos);
		float ndv_low = clamp(dot(wn_low, view_low), 0.0, 1.0);
		float fres_low = clamp(0.03 + 0.9 * pow(1.0 - ndv_low, 5.0), 0.0, 1.0);
		vec3 rdir_low = reflect(-view_low, wn_low);
		vec3 refl_low = mix(sky_color * 0.8, sky_color * 0.44, clamp(rdir_low.y, 0.0, 1.0));
		vec3 base_low = mix(deep_color, shallow_color, 0.22);
		float mdot_low = max(dot(rdir_low, normalize(moon_dir)), 0.0);
		float lane_low = pow(mdot_low, 340.0) * 1.6 + pow(mdot_low, 40.0) * 0.08;
		vec3 col_low = mix(base_low, refl_low, fres_low) + moon_color * lane_low * moon_glitter;
		ALBEDO = base_low * 0.34;
		METALLIC = 0.0;
		ROUGHNESS = clamp(roughness + 0.04, 0.03, 1.0);
		SPECULAR = 0.5;
		EMISSION = col_low * 0.72 + vec3(flash);
	} else {
	float h0 = swell(p, t) * 1.55 + ripples(p, tt);
	float hx = swell(p + vec2(e, 0.0), t) * 1.55 + ripples(p + vec2(e, 0.0), tt);
	float hz = swell(p + vec2(0.0, e), t) * 1.55 + ripples(p + vec2(0.0, e), tt);
	vec3 wn = normalize(vec3((h0 - hx) / e * detail_normal, 1.0, (h0 - hz) / e * detail_normal));

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - wpos);
	float ndv = clamp(dot(wn, view_dir), 0.0, 1.0);
	float fres = clamp(0.025 + 0.975 * pow(1.0 - ndv, 4.8), 0.0, 1.0);

	vec3 rdir = reflect(-view_dir, wn);
	float up_r = clamp(rdir.y, 0.0, 1.0);
	// Dark, glassy sky reflection: brighter toward the horizon, deep above.
	vec3 refl = mix(sky_color * 0.82, sky_color * 0.42, smoothstep(0.0, 0.55, up_r));

	float depth_mix = smoothstep(-1.0, 1.0, ripples(p * 0.38 + vec2(7.0, 2.0), tt * 0.25));
	vec3 base = mix(deep_color, shallow_color, 0.18 + 0.26 * depth_mix);

	// Moon glitter lane: a concentrated broken path of light, not confetti.
	vec3 L = normalize(moon_dir);
	float mdot = max(dot(rdir, L), 0.0);
	float lane = pow(mdot, 520.0) * 2.5 + pow(mdot, 80.0) * 0.22 + pow(mdot, 15.0) * 0.045;
	float glit_noise = noise2(p * 3.8 + vec2(t * 1.2, -t * 0.85)) * 0.62 + noise2(p * 8.7 - vec2(t * 0.7, t * 1.1)) * 0.38;
	float lane_mask = pow(max(mdot, 0.0), 22.0);
	float broken = pow(max(glit_noise - 0.4, 0.0) * 1.9, 2.6);
	float glint = lane + broken * lane_mask * 1.9;

	// A few quiet starlit glints, mostly in the distance.
	float star_noise = noise2(p * vec2(4.2, 6.2) + vec2(t * 0.35, -t * 0.28));
	float sparkle = smoothstep(0.83, 0.9, star_noise) * smoothstep(0.12, 0.65, fres);
	// Faint wave-crest sheen
	float crest = smoothstep(0.25, 0.75, ripples(p * 2.2, tt * 1.25) * 0.5 + 0.5) * 0.025;

	vec3 col = mix(base, refl, fres);
	col += moon_color * glint * moon_glitter;
	col += vec3(0.72, 0.84, 1.0) * sparkle * 0.16 * moon_glitter;
	col += refl * crest;
	col += aurora_color * aurora_tint * (0.02 + fres * 0.17) * (0.7 + 0.3 * sin(p.x * 0.2 + p.y * 0.15 + t * 0.3));

	ALBEDO = base * 0.34;
	METALLIC = 0.0;
	ROUGHNESS = clamp(roughness + ripples(p * 3.6, tt * 1.4) * 0.018, 0.03, 1.0);
	SPECULAR = 0.62;
	EMISSION = col * 0.72 + vec3(flash);
	}
}
