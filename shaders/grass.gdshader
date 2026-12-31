shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
uniform vec3 push = vec3(0.0);
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform vec3 tone_a : source_color = vec3(0.3, 0.42, 0.25);
uniform vec3 tone_b : source_color = vec3(0.45, 0.5, 0.3);
uniform vec3 dry : source_color = vec3(0.58, 0.53, 0.35);
varying vec3 tone;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 r = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	float s = sin(TIME * 1.7 + w.x * 0.6 + w.z * 0.4) * 0.5 + sin(TIME * 3.9 + w.x * 1.9) * 0.2;
	vec3 o = vec3(s * 0.13, 0.0, s * 0.07) * h * h;
	vec2 d = w.xz - push.xz; float l = length(d);
	o.xz += d / max(l, 0.1) * smoothstep(1.1, 0.2, l) * h * 0.35;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * o);
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.55));
	float n = textureLod(noise_t, r.xz * 0.05, 0.0).r, k = fract(sin(dot(r.xz, vec2(12.9, 78.2))) * 43758.5);
	tone = mix(tone_a, tone_b, smoothstep(0.35, 0.65, n)); // 濃綠到橄欖綠
	tone = mix(tone, dry, step(0.88, k) * 0.8); // 枯草
}
void fragment() {
	ALBEDO = mix(tone * 0.15, tone, smoothstep(0.0, 0.85, UV.y)) * COLOR.rgb; ROUGHNESS = 0.55; SPECULAR = 0.25;
	AO = mix(0.35, 1.0, UV.y);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	BACKLIGHT = tone * 0.9 * UV.y;
}
