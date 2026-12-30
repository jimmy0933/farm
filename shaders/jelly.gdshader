shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;
instance uniform float flash = 0.0;
void vertex() { VERTEX += NORMAL * sin(TIME * 5.0 + VERTEX.y * 9.0 + VERTEX.x * 5.0) * 0.012; }
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c * 0.9; ROUGHNESS = 0.06; SPECULAR = 0.8;
	EMISSION = c * (0.18 + f * 0.9) + vec3(1.0, 0.9, 0.7) * flash;
	ALPHA = clamp(0.5 + f * 0.5, 0.0, 1.0);
}
