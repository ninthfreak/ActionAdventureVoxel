shader_type spatial;
// The gas giant in the night sky (docs/night-sky.md): a ball with bands, its rings, and the home
// world, a bright star beside it. On a square that stands as far off as the sky, whatever the
// camera does; blocks hide it. Sun (sun.gd) shows it.
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, skip_vertex_transform;

uniform vec3 toward = vec3(0.0, 0.7, 0.7);    // where it stands in the sky
uniform float radius = 0.02;                  // of the ball, seen from here, in radians
instance uniform float shown = 1.0;                    // 0 not there, 1 full night

const float REACH = 5.0;                      // the square's half, in the ball's radii
const float FAR_OFF = 1000.0;                 // meters: inside what the camera sees, past any map
const float LEAN = 0.38;                      // the rings' slope across the sky, radians
const float OPEN = 0.45;                      // how far open they are: 0 edge on
const vec2 HOME = vec2(3.9, 0.25);            // the home world, off the ball's middle

const vec3 CREAM = vec3(1.0, 0.93, 0.78);
const vec3 TAN = vec3(0.83, 0.67, 0.47);
const vec3 BROWN = vec3(0.6, 0.44, 0.32);

varying vec2 at;

void vertex() {
	at = (UV * 2.0 - 1.0) * vec2(REACH, -REACH);
	vec3 to = normalize(toward);
	vec3 right = normalize(cross(to, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(right, to);
	vec3 off = (to + (right * at.x + up * at.y) * tan(radius)) * FAR_OFF;
	VERTEX = mat3(VIEW_MATRIX) * off;         // turned with the camera, never moved
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = mat2(vec2(cos(LEAN), -sin(LEAN)), vec2(sin(LEAN), cos(LEAN))) * at;
	float px = max(fwidth(at.x), 0.0001);

	float r = length(p);
	float ball = clamp((1.0 - r) / px + 0.5, 0.0, 1.0);
	vec3 n = vec3(p, sqrt(max(1.0 - r * r, 0.0)));
	float lat = dot(n, vec3(0.0, sqrt(1.0 - OPEN * OPEN), OPEN));
	float soft = px * 1.5;
	vec3 color = mix(TAN, CREAM, smoothstep(-soft, soft, sin(lat * 13.0 + 0.6)));
	color = mix(color, BROWN, smoothstep(-soft, soft, 0.07 - abs(lat - 0.3)));
	color *= mix(0.62, 1.0, smoothstep(0.1 - soft, 0.1 + soft, dot(n, normalize(vec3(-0.75, 0.25, 0.6)))));

	float q = length(vec2(p.x, p.y / OPEN));  // how far out in the rings
	float qx = max(fwidth(q), 0.0001);
	float ring = clamp((q - 1.3) / qx + 0.5, 0.0, 1.0) * clamp((2.27 - q) / qx + 0.5, 0.0, 1.0);
	ring *= 1.0 - 0.85 * clamp((0.05 - abs(q - 1.98)) / qx + 0.5, 0.0, 1.0);
	ring *= q < 1.52 ? 0.45 : 0.95;
	vec3 ring_color = mix(TAN, CREAM, q < 1.98 ? 0.9 : 0.45);
	float before = p.y < 0.0 ? 1.0 : 1.0 - ball;     // the far half goes behind the ball

	float solid = ball;
	color = mix(color, ring_color, ring * before);
	solid = max(solid, ring);

	float star = clamp((0.16 - length(p - HOME)) / px + 0.5, 0.0, 1.0);
	color = mix(color, vec3(0.9, 0.96, 1.0), star);
	ALBEDO = color;
	ALPHA = max(solid, star) * shown;
}
