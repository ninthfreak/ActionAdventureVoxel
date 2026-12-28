shader_type canvas_item;
// A portrait's paint (Portrait, runtime/portrait.gd): the figure (drawn on nothing) over a background, smoothed in
// patches the way paint lies (a Kuwahara filter: each pixel takes the mean of the calmest of the four squares round
// it), its colors pulled toward the pigments a painter of this world has, its outline loosened a little by the brush,
// and a canvas grain.

uniform float fray = 0.0;           // how far the brush loosens the figure's outline (Portrait.FRAY)
uniform int bg_mode = 0;            // 0 plain, 1 gradient, 2 drape
uniform vec3 bg_color = vec3(0.2);
uniform float light_x = 1.0;        // +1 light from the viewer's left, -1 from the right
uniform int radius = 7;
uniform vec3 pigments[64];
uniform int pigment_count = 0;
uniform float pull = 0.6;
uniform float seed = 0.0;
uniform sampler2D figure : filter_linear;

vec3 lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
vec3 srgb(vec3 c) { c = max(c, vec3(0.0)); return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); }
vec3 oklab(vec3 c) {
	c = lin(c);
	vec3 lms = vec3(0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b,
		0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b,
		0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b);
	lms = pow(max(lms, vec3(0.0)), vec3(1.0 / 3.0));
	return vec3(0.2104542553 * lms.x + 0.7936177850 * lms.y - 0.0040720468 * lms.z,
		1.9779984951 * lms.x - 2.4285922050 * lms.y + 0.4505937099 * lms.z,
		0.0259040371 * lms.x + 0.7827717662 * lms.y - 0.8086757660 * lms.z);
}
vec3 from_oklab(vec3 l) {
	vec3 lms = vec3(l.x + 0.3963377774 * l.y + 0.2158037573 * l.z, l.x - 0.1055613458 * l.y - 0.0638541728 * l.z,
		l.x - 0.0894841775 * l.y - 1.2914855480 * l.z);
	lms = lms * lms * lms;
	return srgb(vec3(4.0767416621 * lms.x - 3.3077115913 * lms.y + 0.2309699292 * lms.z,
		-1.2684380046 * lms.x + 2.6097574011 * lms.y - 0.3413193965 * lms.z,
		-0.0041960863 * lms.x - 0.7034186147 * lms.y + 1.7076147010 * lms.z));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.3) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

vec3 background(vec2 uv) {
	vec3 c = bg_color;
	// light falls off away from the light's side
	float side = mix(1.12, 0.82, clamp(0.5 - light_x * (uv.x - 0.5), 0.0, 1.0));
	if (bg_mode == 1) {
		float d = distance(uv, vec2(0.5 - 0.12 * light_x, 0.32));
		c *= mix(1.55, 0.7, smoothstep(0.0, 0.85, d));
	} else if (bg_mode == 2) {
		// folds: hanging straight down, their spacing wavering
		float warp = noise(vec2(uv.x * 3.0, uv.y * 1.5)) * 1.4;
		float fold = 0.5 + 0.5 * sin((uv.x * 9.0 + warp) * 6.2831);
		float deep = pow(fold, 1.6);
		c *= mix(0.62, 1.25, deep) * side;
		c *= 0.92 + 0.08 * noise(uv * vec2(30.0, 4.0));
	} else {
		c *= side;
	}
	return c;
}

// The picture at a point before any smoothing: the figure over the background, read a little off where it is along
// strokes at its outline, so the edge frays into the ground.
vec3 scene(vec2 uv) {
	vec2 at = uv;
	if (fray > 0.0) {
		vec2 stroke = vec2(noise(uv * vec2(14.0, 40.0)), noise(uv * vec2(40.0, 14.0) + 7.0)) - 0.5;
		at += stroke * 0.035 * fray;
	}
	vec4 here = texture(figure, uv);
	vec4 f = texture(figure, at);
	float a = here.a;
	vec3 rgb = here.rgb;
	if (fray > 0.0) {
		// only the edge frays: inside the figure the paint is where it is; at and past the edge, strokes carry the
		// figure's color out into the ground and the ground's in
		a = smoothstep(0.35, 0.65, f.a + (noise(uv * 90.0) - 0.5) * 0.45 * fray);
		a = here.a > 0.995 && f.a > 0.5 ? 1.0 : a;
		rgb = here.a > 0.995 ? here.rgb : f.rgb;
	}
	return mix(background(uv), clamp(rgb, 0.0, 1.0), a);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 mean[4];
	vec3 sq[4];
	for (int k = 0; k < 4; k++) { mean[k] = vec3(0.0); sq[k] = vec3(0.0); }
	float n = float((radius + 1) * (radius + 1));
	for (int j = 0; j <= radius; j++) {
		for (int i = 0; i <= radius; i++) {
			vec3 a = scene(UV + vec2(-float(i), -float(j)) * px);
			vec3 b = scene(UV + vec2(float(i), -float(j)) * px);
			vec3 c = scene(UV + vec2(-float(i), float(j)) * px);
			vec3 d = scene(UV + vec2(float(i), float(j)) * px);
			mean[0] += a; sq[0] += a * a;
			mean[1] += b; sq[1] += b * b;
			mean[2] += c; sq[2] += c * c;
			mean[3] += d; sq[3] += d * d;
		}
	}
	vec3 best = vec3(0.0);
	float least = 1e9;
	for (int k = 0; k < 4; k++) {
		vec3 m = mean[k] / n;
		vec3 v = abs(sq[k] / n - m * m);
		float s = v.r + v.g + v.b;
		if (s < least) { least = s; best = m; }
	}
	vec3 col = best;
	if (pigment_count > 0) {
		vec3 lab = oklab(col);
		// a soft nearest: every pigment pulls, the near ones far more, so the pull never jumps from one to the next
		vec2 toward = vec2(0.0);
		float total = 0.0;
		for (int p = 0; p < 64; p++) {
			if (p >= pigment_count) break;
			vec3 q = oklab(pigments[p]);
			vec3 e = lab - q;
			float d = e.x * e.x * 0.6 + e.y * e.y + e.z * e.z;
			float w = exp(-d / 0.0025);
			toward += q.yz * w;
			total += w;
		}
		if (total > 1e-6) {
			lab.yz = mix(lab.yz, toward / total, pull);
		}
		col = from_oklab(lab);
	}
	// brush: the paint's lightness wavers a little along short strokes, their way turning across the picture
	vec2 cellv = UV / px;
	float ang = noise(UV * 3.0 + 3.1) * 3.1416;
	vec2 dir = vec2(cos(ang), sin(ang));
	vec2 q = vec2(dot(cellv, dir), dot(cellv, vec2(-dir.y, dir.x)));
	col *= 0.95 + 0.1 * noise(q * vec2(0.08, 0.9));
	// canvas: a faint weave and grain
	vec2 cell = UV / px;
	float weave = 0.5 + 0.25 * sin(cell.x * 1.6) * sin(cell.y * 1.6);
	col *= 0.965 + 0.05 * weave + 0.03 * (noise(cell * 0.7) - 0.5);
	COLOR = vec4(col, 1.0);
}
