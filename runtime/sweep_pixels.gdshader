// A sweep board's flip pixels (SweepSign): one MultiMesh instance a pixel, each a thin tile, its front (-z) color A
// and its back color B, its edges dark. A pixel shows A at rest at 0 and B turned half round about its vertical axis.
//
// Each instance's custom data says its flip: r, when it started on the sign's own clock (seconds); g, the state it
// flips to (0 A, 1 B). The flip is worked out here from the clock, so the sign writes a pixel only when the carriage
// passes its column, and nothing at all while it stands still.
//
// The gaps between tiles are soon thinner than a pixel of the screen, which would draw some and miss others, in waves
// over the sign. So from where a gap is NEAR screen pixels wide, a tile fills its cell and the gap is painted on it,
// smoothed to what each screen pixel covers; farther off it fades out, and an icon is one clean shape.
shader_type spatial;

uniform float clock = 0.0;
uniform float flip_time = 0.08;
uniform vec4 color_a : source_color = vec4(0.18, 0.13, 0.18, 1.0);
uniform vec4 color_b : source_color = vec4(0.98, 0.76, 0.17, 1.0);
uniform vec4 color_edge : source_color = vec4(0.1, 0.08, 0.1, 1.0);

uniform vec2 cell = vec2(0.03125, 0.028125);   // from one tile to the next, across and down, in meters
uniform float gap = 0.0056;                     // between two tiles

const float NEAR = 3.0;                         // the gap in screen pixels: under this it is painted
const float FADE_FROM = 1.6;                    // under this it fades
const float FADE_TO = 0.5;                      // and here it is gone

varying float face;
varying vec2 at;                                // where on its cell, -0.5 to 0.5
varying flat float painted;                     // how much of the painted gap shows; -1: the gap is a real one

// How much of a stretch `wide` long around `x` (in cells) is gap, `part` of a cell being gap, half at each end.
float covered(float x, float wide, float part) {
	wide = max(wide, 0.0001);
	vec2 ends = x + 0.5 + part * 0.5 + vec2(-0.5, 0.5) * wide;
	vec2 sums = floor(ends) * part + min(fract(ends), vec2(part));
	return clamp((sums.y - sums.x) / wide, 0.0, 1.0);
}

void vertex() {
	float to = INSTANCE_CUSTOM.g;
	float t = clamp((clock - INSTANCE_CUSTOM.r) / max(flip_time, 0.0001), 0.0, 1.0);
	float s = t * t * (3.0 - 2.0 * t);
	float angle = PI * mix(1.0 - to, to, s);
	float c = cos(angle);
	float n = sin(angle);
	mat3 turn = mat3(vec3(c, 0.0, -n), vec3(0.0, 1.0, 0.0), vec3(n, 0.0, c));
	// A screen pixel's size where this tile is, in meters.
	float away = PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : max(-(MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).z, 0.001);
	float pixel = 2.0 * away / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float seen = gap / pixel;
	painted = -1.0;
	if (seen < NEAR) {
		VERTEX.xy *= cell / (cell - vec2(gap));
		painted = smoothstep(FADE_TO, FADE_FROM, seen);
	}
	at = VERTEX.xy / cell;
	VERTEX = turn * VERTEX;
	NORMAL = turn * NORMAL;
	face = COLOR.r;
}

void fragment() {
	vec3 col = face < 0.25 ? color_a.rgb : (face > 0.75 ? color_b.rgb : color_edge.rgb);
	if (painted > 0.0 && (face < 0.25 || face > 0.75)) {
		vec2 part = vec2(gap) / cell;
		vec2 wide = fwidth(at);
		float open = (1.0 - covered(at.x, wide.x, part.x)) * (1.0 - covered(at.y, wide.y, part.y));
		col = mix(col, color_edge.rgb, (1.0 - open) * painted);
	}
	ALBEDO = col;
	ROUGHNESS = 0.8;
}
