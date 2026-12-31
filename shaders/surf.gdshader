// 通用表面：頂點色（sRGB）× 材質貼圖 + 細節法線 + 烘焙遮蔽 + 月光輪廓光
shader_type spatial;
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_mix = 1.0;      // 貼圖影響顏色的程度
uniform float tex_gain = 1.8;
uniform float uv_scale = 1.0;
uniform float bump = 1.0;
uniform float metal = 0.0;
uniform float rough_mul = 1.0;
uniform float rim = 0.35;
uniform vec3 rim_col : source_color = vec3(0.45, 0.85, 0.95);
uniform float skin = 0.0;        // 1 = 生物皮膚：斑駁、透光、微濕
uniform float desat = 0.0;
instance uniform vec4 all_tint = vec4(1.0, 1.0, 1.0, 0.0); // rgb = 染色，a = 積雪量
instance uniform float flash = 0.0;
instance uniform vec3 cloth_tint = vec3(1.0);
varying vec3 tint;
void vertex() {
	vec3 c = COLOR.rgb;
	tint = pow(c, vec3(2.2)) * mix(vec3(1.0), cloth_tint, UV2.x);
}
void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 t = texture(tex_a, uv).rgb;
	float lum = dot(t, vec3(0.3, 0.6, 0.1)); t = mix(t, vec3(lum), desat);
	vec2 nx = texture(tex_n, uv).rg * 2.0 - 1.0;
	vec3 p1 = dFdx(VERTEX), p2 = dFdy(VERTEX);
	vec2 u1 = dFdx(uv), u2 = dFdy(uv);
	vec3 n = normalize(NORMAL);
	vec3 q2 = cross(p2, n), q1 = cross(n, p1);
	vec3 T = q2 * u1.x + q1 * u2.x;
	vec3 B = q2 * u1.y + q1 * u2.y;
	float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
	n = normalize(n + (T * nx.x - B * nx.y) * inv * bump * 0.9);
	NORMAL = n;
	float ao = COLOR.a;
	ALBEDO = tint * mix(vec3(1.0), t * tex_gain, tex_mix) * mix(0.35, 1.0, ao);
	ALBEDO *= all_tint.rgb;
	float up = smoothstep(0.45, 0.8, (INV_VIEW_MATRIX * vec4(n, 0.0)).y + lum * 0.2) * all_tint.a;
	ALBEDO = mix(ALBEDO, vec3(0.75, 0.85, 0.95), up);
	float sk = skin * (1.0 - UV2.x);
	float mot = dot(texture(tex_a, uv * 0.23 + 0.31).rgb, vec3(0.5, 0.4, 0.1)) * 2.4;
	ALBEDO *= mix(vec3(1.0), mix(vec3(0.62, 0.55, 0.6), vec3(1.15, 1.12, 1.0), smoothstep(0.35, 1.0, mot)), sk);
	BACKLIGHT = tint * vec3(0.4, 0.2, 0.12) * sk;
	AO = ao;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = clamp(UV2.y * rough_mul * mix(1.0, 0.72, sk) * (0.75 + lum * 0.6), 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.5;
	float f = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.5);
	EMISSION = rim_col * f * rim * ao * clamp(n.y * 0.5 + 0.7, 0.0, 1.0) * 0.35 + vec3(1.0, 0.85, 0.6) * flash;
}
