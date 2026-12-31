// 地面：草地與青苔石板路以高度混合，低窪處積水反射月光
shader_type spatial;
uniform sampler2D grass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform vec3 tint_lo = vec3(0.42, 0.72, 0.42);
uniform vec3 tint_hi = vec3(0.75, 0.85, 0.55);
uniform vec3 path_tint = vec3(0.95, 1.0, 0.98);
uniform float wet = 1.0;      // 積水
uniform float soil = 1.0;     // 裸土
uniform float lava = 0.0;     // 熔岩裂縫
uniform float snow = 0.0;     // 雪地閃光
uniform float dune = 0.0;     // 沙紋
uniform float path_on = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float n1 = texture(noise_t, p * 0.021).r, n2 = texture(noise_t, p * 0.11).r;
	float w = (n1 - 0.5) * 5.0;
	float d = min(abs(p.x + w), abs(p.y + w * 0.8));
	d = min(d, abs(length(p) - 11.0) + 0.5);
	float m = smoothstep(2.1, 1.3, d + (n2 - 0.5) * 1.6) * step(length(p), 60.0) * path_on;
	vec3 ga = texture(grass_a, p * 0.23).rgb, pa = texture(path_a, p * 0.3).rgb;
	float hg = dot(ga, vec3(0.4)), hp = dot(pa, vec3(0.4));
	m = smoothstep(0.42, 0.58, m + (hp - hg) * 0.5 * step(0.02, m) * step(m, 0.98));
	vec2 nn = mix(texture(grass_n, p * 0.23).rg, texture(path_n, p * 0.3).rg, m) * 2.0 - 1.0;
	float puddle = smoothstep(0.56, 0.66, texture(noise_t, p * 0.043 + 0.37).r) * (0.35 + 0.65 * m) * smoothstep(0.55, 0.25, mix(hg, hp, m)) * wet;
	nn.x += dune * sin(p.x * 5.0 + n1 * 22.0 + p.y * 1.4) * 0.28 * (1.0 - m);
	nn *= (1.0 - puddle * 0.95) * 1.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(nn.x, 1.0, -nn.y, 0.0)).xyz);
	vec3 g = ga * mix(tint_lo, tint_hi, n1) * 1.15;
	ALBEDO = mix(g, pa * path_tint * 0.95, m) * (0.65 + n2 * 0.6) * mix(1.0, 0.45, puddle);
	float big = texture(noise_t, p * 0.012 + 0.6).r;
	ALBEDO *= mix(0.6, 1.15, smoothstep(0.32, 0.62, big));
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(1.15, 0.85, 0.6), smoothstep(0.55, 0.7, n2) * (1.0 - m) * 0.7 * soil); // 裸土
	ROUGHNESS = mix(mix(0.95, 0.72, m), 0.06, puddle);
	SPECULAR = 0.5;
	if (lava > 0.0) {
		float c1 = abs(texture(noise_t, p * 0.035 + 0.1).r - 0.5), c2 = abs(texture(noise_t, p * 0.09 + 0.7).r - 0.5);
		float glow = smoothstep(0.02, 0.0, c1) + smoothstep(0.012, 0.0, c2) * 0.6 * smoothstep(0.12, 0.02, c1);
		float hot = smoothstep(0.075, 0.0, c1) * 0.16;
		float pul = 0.8 + 0.2 * sin(TIME * 1.4 + n2 * 20.0);
		EMISSION = (vec3(2.6, 0.55, 0.05) * glow * (0.5 + hg * 1.3) + vec3(0.7, 0.09, 0.01) * hot) * pul * lava;
		ALBEDO *= 1.0 - clamp(glow, 0.0, 1.0) * 0.8;
	}
	if (snow > 0.0) {
		float s = fract(sin(dot(floor(p * 60.0), vec2(12.9898, 78.233))) * 43758.5);
		float tw = pow(max(0.0, sin(s * 90.0 + dot(VIEW, vec3(23.0, 31.0, 17.0)))), 24.0) * step(0.985, s) * smoothstep(14.0, 2.0, length(VERTEX));
		EMISSION += vec3(0.8, 0.95, 1.2) * tw * snow; ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.8, 0.95, 1.15), 0.5);
	}
}
