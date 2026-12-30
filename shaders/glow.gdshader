shader_type spatial;
render_mode unshaded;
uniform float power = 1.35;
instance uniform float flash = 0.0;
void fragment() { ALBEDO = pow(COLOR.rgb, vec3(2.2)) * power + vec3(flash); }
