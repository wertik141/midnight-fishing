shader_type sky;

uniform vec3 top_color : source_color = vec3(0.01, 0.03, 0.09);
uniform vec3 horizon_color : source_color = vec3(0.08, 0.16, 0.3);
uniform vec3 glow_color : source_color = vec3(0.3, 0.45, 0.7);
uniform vec3 moon_dir = vec3(-0.3, 0.3, -1.0);
uniform vec3 moon_color : source_color = vec3(0.86, 0.92, 1.0);
uniform float moon_size = 0.042;
uniform float star_intensity = 1.0;
uniform float cloud_amount = 0.3;
uniform float aurora_intensity = 0.0;
uniform vec3 aurora_a : source_color = vec3(0.2, 1.0, 0.7);
uniform vec3 aurora_b : source_color = vec3(0.4, 0.4, 1.0);
uniform float sky_drift = 0.004;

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

float fbm2(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise2(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		vec3 i3 = floor(p);
		vec3 f = fract(p);
		f = f * f * (3.0 - 2.0 * f);
		float n000 = hash31(i3);
		float n100 = hash31(i3 + vec3(1.0, 0.0, 0.0));
		float n010 = hash31(i3 + vec3(0.0, 1.0, 0.0));
		float n110 = hash31(i3 + vec3(1.0, 1.0, 0.0));
		float n001 = hash31(i3 + vec3(0.0, 0.0, 1.0));
		float n101 = hash31(i3 + vec3(1.0, 0.0, 1.0));
		float n011 = hash31(i3 + vec3(0.0, 1.0, 1.0));
		float n111 = hash31(i3 + vec3(1.0, 1.0, 1.0));
		v += a * mix(
			mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
			mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
			f.z);
		p = p * 2.07 + vec3(11.7, 5.3, 8.1);
		a *= 0.5;
	}
	return v;
}

float star_layer(vec3 d, float scale, float sparse, float size_mult) {
	vec3 p = d * scale;
	vec3 id = floor(p);
	vec3 f = fract(p) - 0.5;
	float rnd = hash31(id);
	if (rnd < sparse) {
		return 0.0;
	}
	vec3 off = (vec3(hash31(id + 1.7), hash31(id + 3.1), hash31(id + 5.3)) - 0.5) * 0.6;
	float dist = length(f - off);
	float size = (0.05 + 0.085 * hash31(id + 9.1)) * size_mult;
	float core = smoothstep(size, 0.0, dist);
	float twinkle = 0.7 + 0.3 * sin(TIME * (1.1 + rnd * 2.8) + rnd * 90.0);
	float bright = 0.35 + 0.65 * hash31(id + 13.7);
	float tint = hash31(id + 21.3);
	vec3 sc = mix(vec3(0.72, 0.84, 1.0), vec3(1.0, 0.86, 0.7), tint);
	sc = mix(sc, vec3(1.0), core * 0.5);
	return core * twinkle * bright * core;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	float up = clamp(h, 0.0, 1.0);
	float t = TIME;

	vec3 col = mix(horizon_color, top_color, pow(up, 0.52));
	col = mix(col, glow_color, pow(1.0 - up, 9.0) * 0.42);

	vec3 L = normalize(moon_dir);
	float md = dot(d, L);

	// Below the horizon: a dark, soft abyss.
	if (h < 0.0) {
		col = mix(horizon_color * 0.8, vec3(0.006, 0.012, 0.024), clamp(-h * 5.0, 0.0, 1.0));
	}

	// Milky way dust band.
	vec3 mw_axis = normalize(vec3(0.82, 0.26, 0.48));
	float band = exp(-pow(dot(d, mw_axis) / 0.3, 2.0));
	float mw_noise = fbm3(d * 4.2 + vec3(0.0, t * 0.0015, 0.0));
	float mw_dust = smoothstep(0.32, 0.78, band) * (0.35 + 0.65 * mw_noise);
	vec3 star_col = vec3(0.0);
	float star_vis = star_intensity * smoothstep(0.0, 0.22, h);
	star_col += vec3(0.78, 0.86, 1.0) * star_layer(d, 52.0, 0.94, 1.0) * 1.9;
	star_col += vec3(0.86, 0.9, 1.0) * star_layer(d, 97.0, 0.955, 0.8) * 1.05;
	star_col += vec3(1.0, 0.88, 0.74) * star_layer(d, 34.0, 0.972, 1.55) * 2.6;
	col += vec3(0.14, 0.2, 0.4) * mw_dust * 0.45 * star_vis * 1.2;
	// denser star dust inside the milky way
	col += star_col * mw_dust * 0.55 * star_vis;

	// Clouds (before stars get masked).
	float cloud = 0.0;
	vec2 cloud_tint_src = vec2(0.0);
	if (h > -0.02) {
		vec2 cp = d.xz / (max(h, 0.0) + 0.17) * 1.35;
		cp += vec2(t * sky_drift, t * sky_drift * 0.35);
		float c1 = fbm2(cp * 0.95 + vec2(2.1, 7.3));
		float c2 = fbm2(cp * 2.1 - vec2(5.0, 1.2) + t * sky_drift * 0.6);
		float n = c1 * 0.72 + c2 * 0.38 - 0.05 + (cloud_amount - 0.5) * 0.52;
		cloud = smoothstep(0.35, 0.63, n);
		cloud *= smoothstep(-0.02, 0.12, h);
	}

	col += star_col * star_vis * (1.0 - cloud * 0.78);

	// Moon disc and halo.
	float cos_out = cos(moon_size);
	float cos_in = cos(moon_size * 0.9);
	float disc = smoothstep(cos_out, cos_in, md);
	vec3 right_v = normalize(cross(L, vec3(0.0, 1.0, 0.0)));
	vec3 up_v = cross(right_v, L);
	vec2 mp = vec2(dot(d, right_v), dot(d, up_v)) / moon_size;
	float maria = fbm2(mp * 2.4 + vec2(3.1, 1.7));
	float mare = smoothstep(0.47, 0.68, maria);
	float limb = 1.0 - smoothstep(0.65, 1.0, length(mp));
	vec3 moon_col = moon_color * (0.96 - 0.3 * mare) * (0.84 + 0.16 * limb);
	// soft terminator shadow on one edge for a crescent feel
	float crescent = smoothstep(-0.2, 0.5, mp.x * 0.75 + mp.y * 0.35 + 0.1);
	moon_col *= mix(0.42, 1.0, crescent);

	float halo = pow(max(md, 0.0), 2600.0) * 1.7
		+ pow(max(md, 0.0), 190.0) * 0.32
		+ pow(max(md, 0.0), 22.0) * 0.1;
	col += moon_color * halo * (1.0 - cloud * 0.65);
	col = mix(col, moon_col, disc * (1.0 - cloud * 0.5));

	// Clouds composited over stars and moon.
	if (cloud > 0.001) {
		vec3 cloud_dark = horizon_color * 0.6 + top_color * 0.5;
		vec3 cloud_lit = moon_color * 0.42 + glow_color * 0.22;
		vec3 cloud_col = mix(cloud_dark, cloud_lit, 0.25 + 0.55 * cloud + 0.25 * pow(max(md, 0.0), 12.0));
		col = mix(col, cloud_col, cloud * 0.78);
	}

	// Aurora curtains.
	if (aurora_intensity > 0.001) {
		float az = atan(d.x, -d.z);
		float curtain = 0.0;
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float wave = sin(az * (2.6 + fi * 1.5) + t * 0.045 * (1.0 + fi * 0.35) + fi * 2.1 + sin(az * 6.0 + t * 0.025) * 0.8);
			float center = 0.3 + 0.09 * fi + 0.075 * sin(az * 2.1 + fi * 1.4);
			float width = 0.09 + 0.035 * fi;
			float b = exp(-pow((h - center + wave * 0.05) / width, 2.0));
			float rays = 0.5 + 0.5 * fbm2(vec2(az * 15.0 + fi * 7.0, h * 2.2 + t * 0.05 + fi * 3.0));
			rays *= 0.72 + 0.28 * sin(az * 46.0 + t * 0.1 + fbm2(vec2(az * 4.5, t * 0.035)) * 5.0);
			curtain += b * rays * (1.0 - 0.22 * fi);
		}
		vec3 acol = mix(aurora_a, aurora_b, smoothstep(0.16, 0.62, up));
		col += acol * curtain * aurora_intensity * 0.72 * smoothstep(0.02, 0.15, h);
	}

	COLOR = max(col, vec3(0.0));
}
