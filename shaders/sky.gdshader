shader_type sky;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform vec3 moon_dir = vec3(-0.45, 0.5, -0.74);
uniform vec3 hor = vec3(0.035, 0.12, 0.13);       // 地平線
uniform vec3 zen = vec3(0.005, 0.018, 0.038);     // 天頂
uniform vec3 halo = vec3(0.16, 0.2, 0.17);        // 月／日暈
uniform vec3 disc = vec3(1.25, 1.18, 0.96);
uniform vec3 cloud_lo = vec3(0.03, 0.075, 0.085);
uniform vec3 cloud_hi = vec3(0.36, 0.38, 0.31);
uniform float cloud = 1.0;
uniform float stars = 1.0;
uniform float aurora = 0.0;
uniform float crater_on = 1.0;
uniform float disc_r = 0.085;
float hash(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void sky() {
	vec3 d = EYEDIR; vec3 md = normalize(moon_dir);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(hor, zen, pow(h, 0.45));
	float a = dot(d, md);
	c += halo * (pow(max(a, 0.0), 24.0) + 0.35 * pow(max(a, 0.0), 5.0) * (1.0 - h)) + halo * 2.8 * pow(max(a, 0.0), 420.0) * 0.6;
	vec2 cu = d.xz / (h + 0.18);
	float n = texture(noise_t, cu * 0.09).r * 0.6 + texture(noise_t, cu * 0.23 + 0.3).r * 0.28 + texture(noise_t, cu * 0.61).r * 0.12;
	float cl = smoothstep(0.46, 0.74, n) * smoothstep(0.02, 0.22, d.y) * cloud;
	for (int i = 0; i < 2; i++) { // 圓點星星，兩層大小
		vec3 q = d * (i == 0 ? 70.0 : 150.0); vec3 g = floor(q); vec3 o = vec3(hash(g + 1.0), hash(g + 5.0), hash(g + 9.0)) * 0.5 + 0.25;
		float b = step(i == 0 ? 0.982 : 0.965, hash(g)) * smoothstep(0.32, 0.0, length(q - g - o));
		c += mix(vec3(0.7, 0.85, 1.0), vec3(1.0, 0.85, 0.65), hash(g + 7.0)) * b * b * (0.4 + hash(g + 3.0) * 1.5) * stars * smoothstep(0.04, 0.35, d.y) * (1.0 - cl);
	}
	c += vec3(0.05, 0.07, 0.1) * smoothstep(0.5, 0.75, n) * exp(-pow(dot(d, normalize(vec3(0.7, 0.45, 0.5))) * 3.5, 2.0)) * stars; // 銀河
	if (aurora > 0.0 && d.y > 0.02) {
		vec2 u = d.xz / (d.y + 0.25); float w = texture(noise_t, vec2(u.x * 0.05 + TIME * 0.002, 0.3)).r * 2.6 + texture(noise_t, u * 0.04 + TIME * 0.003).r * 1.2;
		float b = pow(0.5 + 0.5 * sin(u.y * 1.7 + w * 5.0), 7.0) * smoothstep(0.03, 0.28, d.y) * smoothstep(0.95, 0.45, d.y);
		float ray = 0.55 + 0.45 * texture(noise_t, vec2(u.x * 0.6 + w * 0.2, 0.1)).r * 2.0;
		c += mix(vec3(0.05, 0.95, 0.5), vec3(0.45, 0.2, 0.95), smoothstep(0.2, 0.7, d.y)) * b * ray * 0.55 * aurora;
	}
	float r = disc_r; float md2 = acos(clamp(a, -1.0, 1.0));
	if (md2 < r) {
		vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), md)), y = cross(md, x);
		vec2 q = vec2(dot(d, x), dot(d, y)) / r;
		float crater = texture(noise_t, q * 0.16 + 0.2).r * 0.65 + texture(noise_t, q * 0.45).r * 0.35;
		vec3 mc = mix(disc * mix(1.0, 0.44, crater_on), disc, smoothstep(0.35, 0.62, crater));
		mc *= 1.55 * sqrt(max(0.0, 1.0 - dot(q, q) * 0.55));
		c = mix(c, mc, smoothstep(r, r * 0.975, md2));
	}
	vec3 lit = mix(cloud_lo, cloud_hi, pow(max(a, 0.0), 7.0));
	c = mix(c, lit * (0.6 + n * 0.7), cl * 0.8);
	COLOR = c * (d.y < 0.0 ? 0.6 : 1.0);
}
