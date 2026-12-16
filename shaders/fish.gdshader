shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.6, 0.45, 0.25);
uniform vec3 belly_color : source_color = vec3(0.92, 0.85, 0.7);
uniform vec3 accent_color : source_color = vec3(0.1, 0.12, 0.1);
uniform vec3 emission_color : source_color = vec3(0.0, 0.0, 0.0);
uniform float emission_strength = 0.0;
uniform int pattern = 0;
uniform float pattern_scale = 1.0;
uniform float metallic = 0.35;
uniform float roughness = 0.28;
uniform float swim_speed = 2.6;
uniform float swim_amp = 0.055;
uniform float body_height = 0.15;

varying vec3 lp;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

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

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise3(p);
		p = p * 2.03 + vec3(11.7, 5.3, 8.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	lp = VERTEX;
	float tail_w = smoothstep(0.0, 0.62, VERTEX.x);
	float wave = sin(TIME * swim_speed - VERTEX.x * 5.5);
	VERTEX.z += wave * swim_amp * tail_w * (0.35 + 0.65 * tail_w);
	VERTEX.y += sin(TIME * swim_speed * 0.5 + VERTEX.x * 3.0) * swim_amp * 0.06;
}

void fragment() {
	float v = lp.y / max(body_height, 0.001);
	float belly = smoothstep(0.18, -0.85, v);
	vec3 col = mix(base_color, belly_color, belly * 0.92);
	col *= mix(1.12, 0.7, smoothstep(-0.1, 1.0, v));

	float emit_mask = 0.0;
	float pscale = max(pattern_scale, 0.2);

	if (pattern == 0) {
		// Perch: bold dark vertical bars.
		float bx = lp.x * 44.0 + sin(v * 2.4) * 0.5;
		float band = smoothstep(0.2, 0.55, cos(bx) * 0.5 + 0.5);
		float upper = smoothstep(-0.78, -0.1, v);
		col = mix(col, accent_color, band * upper * 0.88);
		// dark nape stripe & glowing flank tint
		col += vec3(0.08, 0.06, 0.02) * smoothstep(0.1, 0.9, v) * (1.0 - band);
	} else if (pattern == 1) {
		// Trout: dense dark speckles and ember-red dots.
		float n = noise3(lp * vec3(34.0, 48.0, 34.0) / sqrt(pscale));
		float sp = smoothstep(0.58, 0.66, n);
		float upper = smoothstep(-0.35, 0.45, v);
		col = mix(col, accent_color, sp * (0.35 + 0.55 * upper));
		float rn = noise3(lp * vec3(24.0, 34.0, 24.0) + 17.0);
		float red = smoothstep(0.68, 0.75, rn) * smoothstep(-0.1, 0.55, v);
		col = mix(col, vec3(0.93, 0.33, 0.12), red * 0.85);
		// rosy lateral band
		col = mix(col, vec3(0.96, 0.52, 0.32), exp(-pow((v + 0.08) * 5.0, 2.0)) * 0.22);
	} else if (pattern == 2) {
		// Pike: pale bean-shaped spots on a dark green back.
		float n = noise3(lp * vec3(21.0, 36.0, 21.0) / sqrt(pscale) + 3.7);
		float spots = smoothstep(0.6, 0.67, n) * smoothstep(-0.65, -0.05, v);
		col = mix(col, accent_color, spots * 0.8);
		float back = smoothstep(-0.2, 0.9, v);
		col = mix(col, base_color * 0.72, back * 0.35);
		float bars = smoothstep(0.55, 0.9, cos(lp.x * 31.0 + v) * 0.5 + 0.5);
		col *= 1.0 - bars * 0.12;
	} else if (pattern == 3) {
		// Carp / bream: overlapping armour scales.
		vec2 sp = vec2(lp.x * 25.0 / pscale, v * 5.5);
		vec2 cell = floor(sp);
		sp.x += mod(cell.y, 2.0) * 0.5;
		vec2 f = fract(sp) - vec2(0.5, 0.35);
		float d = length(f * vec2(1.0, 1.15));
		float rim = smoothstep(0.40, 0.5, d) * (1.0 - smoothstep(0.5, 0.58, d));
		float fill_l = 1.0 - smoothstep(0.05, 0.5, d);
		col *= 0.82 + 0.32 * fill_l;
		col = mix(col, accent_color, rim * 0.55);
		col += vec3(0.12, 0.08, 0.03) * pow(fill_l, 3.0) * 0.5;
	} else if (pattern == 4) {
		// Walleye: golden marble camouflage.
		float n = fbm3(lp * vec3(13.0, 19.0, 13.0) / pscale + 4.2);
		float m = smoothstep(0.43, 0.6, n) * smoothstep(-0.55, 0.15, v);
		col = mix(col, accent_color, m * 0.8);
		float gold = smoothstep(0.35, 0.7, fbm3(lp * vec3(8.0, 12.0, 8.0) + 9.4));
		col += vec3(0.22, 0.16, 0.03) * gold * smoothstep(-0.3, 0.8, v) * 0.5;
	} else if (pattern == 5) {
		// Phantom Koi: white silk with ember-orange and ink patches.
		float n = fbm3(lp * vec3(6.5, 9.0, 6.5) / pscale + 1.7);
		float p1 = smoothstep(0.46, 0.54, n);
		col = mix(col, accent_color, p1 * 0.93);
		float n2 = fbm3(lp * vec3(11.0, 15.0, 11.0) + 8.1);
		float p2 = smoothstep(0.62, 0.7, n2);
		col = mix(col, vec3(0.09, 0.07, 0.1), p2 * 0.72);
		float n3 = fbm3(lp * vec3(17.0, 22.0, 17.0) + 21.0);
		col = mix(col, vec3(0.99, 0.88, 0.62), smoothstep(0.63, 0.72, n3) * 0.55);
		emit_mask = p1 * 0.9 + p2 * 0.25;
	} else if (pattern == 6) {
		// Catfish: slate back, pale belly, small dark speckles.
		float n = noise3(lp * vec3(26.0, 38.0, 26.0) + 2.0);
		float sp = smoothstep(0.61, 0.68, n);
		col = mix(base_color * (0.72 + 0.35 * smoothstep(-0.5, 0.65, v)), belly_color, belly * 0.86);
		col = mix(col, accent_color, sp * 0.6 * smoothstep(-0.45, 0.35, v));
		col += vec3(0.05, 0.07, 0.1) * smoothstep(0.1, 0.9, v);
	} else if (pattern == 7) {
		// Eel: bronze-olive back fading into a silver belly.
		col = mix(base_color, belly_color, pow(belly, 1.25) * 0.95);
		float n = noise3(lp * vec3(18.0, 26.0, 18.0) + 6.0);
		col *= 0.86 + 0.28 * n;
		col += vec3(0.08, 0.09, 0.04) * smoothstep(0.2, 0.95, v);
		// fine lateral line
		col += vec3(0.18, 0.2, 0.16) * exp(-pow((v - 0.05) * 12.0, 2.0));
	} else if (pattern == 8) {
		// Sturgeon: bony diamond lattice over grey-olive skin.
		float dx = lp.x * 30.0 / pscale + v * 1.9;
		float dy = v * 4.6 - lp.x * 3.5;
		float diamond = abs(sin(dx)) * abs(sin(dy));
		float ridge = smoothstep(0.55, 0.85, diamond);
		col = mix(col, base_color * 0.72, smoothstep(-0.2, 0.85, v) * 0.35);
		col = mix(col, accent_color, ridge * 0.38);
		col *= 0.9 + 0.18 * noise3(lp * vec3(40.0, 30.0, 40.0));
	} else if (pattern == 9) {
		// Moonfall Leviathan: midnight abyss hide lit by living constellations.
		col = mix(base_color, belly_color, pow(belly, 1.35) * 0.5);
		col = mix(col, vec3(0.015, 0.035, 0.11), smoothstep(0.05, 0.95, v) * 0.55);
		// subtle large-scale depth mottling
		float mott = fbm3(lp * vec3(7.0, 10.0, 7.0) + 2.0);
		col *= 0.78 + 0.44 * mott;
		float n1 = noise3(lp * vec3(34.0, 48.0, 34.0) + 5.0);
		float g1 = smoothstep(0.64, 0.69, n1);
		float n2 = noise3(lp * vec3(17.0, 25.0, 17.0) + 13.0);
		float g2 = smoothstep(0.68, 0.73, n2) * 0.75;
		// glowing lateral line and a few luminous lateral streaks
		float line = exp(-pow((v - 0.22 - 0.08 * sin(lp.x * 15.0)) * 22.0, 2.0)) * 0.5;
		float streak = smoothstep(0.05, 0.0, abs(v - 0.55 - 0.1 * sin(lp.x * 21.0 + 1.0))) * smoothstep(0.0, 0.4, mott - 0.35) * 0.35;
		float pulse = 0.7 + 0.3 * sin(TIME * 2.1 + lp.x * 8.0 + v * 4.0);
		float glow_mask = clamp(g1 + g2 + line + streak, 0.0, 1.0);
		col = mix(col, accent_color, glow_mask * 0.8);
		emit_mask = (0.015 + glow_mask * 0.9) * pulse;
	} else {
		// Tench: olive-gold with tiny dark freckles.
		col = mix(base_color, belly_color, pow(belly, 1.4) * 0.8);
		float n = noise3(lp * vec3(44.0, 54.0, 44.0) / sqrt(pscale) + 1.0);
		float sp = smoothstep(0.63, 0.7, n) * smoothstep(-0.4, 0.3, v);
		col = mix(col, accent_color, sp * 0.55);
		col += vec3(0.1, 0.11, 0.02) * smoothstep(-0.1, 0.8, v) * 0.4;
	}

	// Micro sparkle for wet, living scales.
	float micro = noise3(lp * 95.0);
	float wet = 0.86 + 0.28 * micro;

	ALBEDO = col * 0.92;
	METALLIC = metallic;
	ROUGHNESS = clamp(roughness + (micro - 0.5) * 0.12, 0.06, 0.85);
	SPECULAR = 0.68;
	EMISSION = emission_color * emission_strength * emit_mask + col * 0.035 * wet;
}
