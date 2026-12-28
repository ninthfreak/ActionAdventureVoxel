// A slot of a static sign (StaticSign): the sign's ground color, and paint where the icon's drawing says, as much as
// it says (the drawing's alpha). The drawing is drawn square in the middle of the slot; the slot's ground shows round
// it. Paint is a little glossier than the ground.
shader_type spatial;

uniform sampler2D drawing : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_drawing = false;
uniform vec4 ground : source_color = vec4(0.78, 0.86, 0.82, 1.0);
uniform vec4 paint : source_color = vec4(0.18, 0.13, 0.18, 1.0);
// The drawing's share of the slot, across and up.
uniform vec2 square = vec2(1.0, 1.0);

void fragment() {
	vec2 uv = (UV - (vec2(1.0) - square) * 0.5) / square;
	float a = 0.0;
	if (has_drawing && uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
		a = texture(drawing, uv).a;
	}
	ALBEDO = mix(ground.rgb, paint.rgb, a);
	ROUGHNESS = mix(0.85, 0.6, a);
}
