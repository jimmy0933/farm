shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform vec3 push = vec3(0.0);
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = UV.y;
	float s = sin(TIME * 1.7 + w.x * 0.6 + w.z * 0.4) * 0.5 + sin(TIME * 3.9 + w.x * 1.9) * 0.2;
	vec3 o = vec3(s * 0.13, 0.0, s * 0.07) * h * h;
	vec2 d = w.xz - push.xz; float l = length(d);
	o.xz += d / max(l, 0.1) * smoothstep(1.1, 0.2, l) * h * 0.35;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * o);
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.7));
}
void fragment() {
	vec3 lo = vec3(0.008, 0.03, 0.02), hi = vec3(0.13, 0.27, 0.12);
	ALBEDO = mix(lo, hi, UV.y) * COLOR.rgb; ROUGHNESS = 0.9;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	BACKLIGHT = vec3(0.06, 0.12, 0.05) * UV.y;
}
