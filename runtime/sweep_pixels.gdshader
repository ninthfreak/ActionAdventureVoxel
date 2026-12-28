// A sweep board's flip pixels (SweepSign): one MultiMesh instance a pixel, each a thin tile, its front (-z) color A
// and its back color B, its edges dark. A pixel shows A at rest at 0 and B turned half round about its vertical axis.
//
// Each instance's custom data says its flip: r, when it started on the sign's own clock (seconds); g, the state it
// flips to (0 A, 1 B). The flip is worked out here from the clock, so the sign writes a pixel only when the carriage
// passes its column, and nothing at all while it stands still.
shader_type spatial;

uniform float clock = 0.0;
uniform float flip_time = 0.08;
uniform vec4 color_a : source_color = vec4(0.18, 0.13, 0.18, 1.0);
uniform vec4 color_b : source_color = vec4(0.98, 0.76, 0.17, 1.0);
uniform vec4 color_edge : source_color = vec4(0.1, 0.08, 0.1, 1.0);

varying float face;

void vertex() {
	float to = INSTANCE_CUSTOM.g;
	float t = clamp((clock - INSTANCE_CUSTOM.r) / max(flip_time, 0.0001), 0.0, 1.0);
	float s = t * t * (3.0 - 2.0 * t);
	float angle = PI * mix(1.0 - to, to, s);
	float c = cos(angle);
	float n = sin(angle);
	mat3 turn = mat3(vec3(c, 0.0, -n), vec3(0.0, 1.0, 0.0), vec3(n, 0.0, c));
	VERTEX = turn * VERTEX;
	NORMAL = turn * NORMAL;
	face = COLOR.r;
}

void fragment() {
	vec3 col = face < 0.25 ? color_a.rgb : (face > 0.75 ? color_b.rgb : color_edge.rgb);
	ALBEDO = col;
	ROUGHNESS = 0.8;
}
