shader_type sky;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform vec3 moon_dir = vec3(-0.45, 0.5, -0.74);
float hash(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void sky() {
	vec3 d = EYEDIR; vec3 md = normalize(moon_dir);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(vec3(0.035, 0.12, 0.13), vec3(0.005, 0.018, 0.038), pow(h, 0.45));
	float a = dot(d, md);
	c += vec3(0.16, 0.2, 0.17) * pow(max(a, 0.0), 24.0) + vec3(0.5, 0.5, 0.38) * pow(max(a, 0.0), 420.0) * 0.6;
	vec2 cu = d.xz / (h + 0.18);
	float n = texture(noise_t, cu * 0.09).r * 0.6 + texture(noise_t, cu * 0.23 + 0.3).r * 0.28 + texture(noise_t, cu * 0.61).r * 0.12;
	float cl = smoothstep(0.46, 0.74, n) * smoothstep(0.02, 0.22, d.y);
	for (int i = 0; i < 2; i++) { // 圓點星星，兩層大小
		vec3 q = d * (i == 0 ? 70.0 : 150.0); vec3 g = floor(q); vec3 o = vec3(hash(g + 1.0), hash(g + 5.0), hash(g + 9.0)) * 0.5 + 0.25;
		float b = step(i == 0 ? 0.982 : 0.965, hash(g)) * smoothstep(0.32, 0.0, length(q - g - o));
		c += mix(vec3(0.7, 0.85, 1.0), vec3(1.0, 0.85, 0.65), hash(g + 7.0)) * b * b * (0.4 + hash(g + 3.0) * 1.5) * smoothstep(0.04, 0.35, d.y) * (1.0 - cl);
	}
	c += vec3(0.05, 0.07, 0.1) * smoothstep(0.5, 0.75, n) * exp(-pow(dot(d, normalize(vec3(0.7, 0.45, 0.5))) * 3.5, 2.0)); // 銀河
	float r = 0.085; float md2 = acos(clamp(a, -1.0, 1.0));
	if (md2 < r) {
		vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), md)), y = cross(md, x);
		vec2 q = vec2(dot(d, x), dot(d, y)) / r;
		float crater = texture(noise_t, q * 0.16 + 0.2).r * 0.65 + texture(noise_t, q * 0.45).r * 0.35;
		vec3 mc = mix(vec3(0.55, 0.52, 0.42), vec3(1.25, 1.18, 0.96), smoothstep(0.35, 0.62, crater));
		mc *= 1.55 * sqrt(max(0.0, 1.0 - dot(q, q) * 0.55));
		c = mix(c, mc, smoothstep(r, r * 0.975, md2));
	}
	vec3 lit = mix(vec3(0.03, 0.075, 0.085), vec3(0.36, 0.38, 0.31), pow(max(a, 0.0), 7.0));
	c = mix(c, lit * (0.6 + n * 0.7), cl * 0.8);
	COLOR = c * (d.y < 0.0 ? 0.6 : 1.0);
}
