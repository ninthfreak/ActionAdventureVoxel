// Blocks drawn from a bare shape and a material (docs/voxel-renderer-rework.md,
// section 6). A shape has no UVs: a material's picture is laid on by where the block
// stands in the world, so it runs on from block to block. Every material is a layer of
// one texture array, and each block in a MultiMesh carries its material's number.
//
// What includes this:
//   voxel_blocks_opaque       solid and cutout blocks, as a rule
//   voxel_blocks_soft         the same while the soft cutaway shows
//   voxel_blocks_depth, voxel_blocks_see_through   water, drawn twice
//   ghost                     Build mode's preview
// MaterialRegistry makes their materials.

const int MAX_MATERIALS = 128;

uniform sampler2DArray mat_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float mat_uv_scale[MAX_MATERIALS];    // 1 / world_size
uniform float mat_uv_object[MAX_MATERIALS];   // 0 = laid across blocks, 1 = on the block, turning with it
uniform float mat_variation[MAX_MATERIALS];   // how much each block's shade differs, 0 to 1

uniform bool cutout = false;                  // leaves: holes where the picture has them

uniform bool merged = false;                  // one large face for many blocks (DriveStrip): each still has its shade

uniform float shadow_strength : hint_range(0.0, 1.0) = 0.4;
uniform int bands : hint_range(2, 5) = 3;
// Sprite-artist palette trick: lit pixels lean warm, shadowed pixels lean cool.
uniform vec3 lit_tint : source_color = vec3(1.0, 0.97, 0.89);
uniform vec3 shadow_tint : source_color = vec3(0.78, 0.84, 1.0);

// Driven from player.gd / god_mode.gd:
global uniform float voxel_cutaway;
global uniform vec3 voxel_player_pos;
global uniform float voxel_water_reveal;
// Block-grid-aligned slice plane; blocks above it are affected.
global uniform float voxel_cut_height;
// Horizontal reach of the effect around voxel_player_pos.
global uniform float voxel_cut_radius;
// 1 = in-game soft cutaway (translucent walls, near-invisible ceilings);
// 0 = editor hard slice (blocks above the plane fully removed).
global uniform float voxel_cut_soft;

// Daylight for each cell of a box of them (sky_light.gd), and how much of the dark is shown:
// 0 none of it, for God mode and Claude's pictures; 1 all.
global uniform sampler3D voxel_sky : filter_nearest, repeat_disable;
global uniform vec3 voxel_sky_from;
global uniform vec3 voxel_sky_size;
global uniform float voxel_dark;
// What is left of the day's light: 1 by day, little at night (sun.gd).
global uniform vec3 voxel_day_left;
// What is seen where no light gets, so that nobody is ever quite blind.
const vec3 NO_LIGHT = vec3(0.028, 0.034, 0.05);

// interleaved gradient noise — stable per-pixel screen-door pattern
float ign(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

varying vec3 v_world_pos;
varying vec3 v_object_pos;
varying flat vec3 v_world_normal;
varying flat vec3 v_object_normal;
varying flat vec3 v_cell;
varying flat int v_mat;
varying float v_sky;                          // set by a fragment() that is lit, from daylight()

// A cell is named by the middle of its bottom (Orientations.cell_at), so its corners are
// half a block off the whole numbers. With this added, a repeat starts at a block's edge.
const vec3 TO_CORNER = vec3(0.5, 0.0, 0.5);

void vertex() {
	v_object_pos = VERTEX + TO_CORNER;
	v_object_normal = NORMAL;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + TO_CORNER;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// From the block's middle, which stays put however it is turned. Its origin does not.
	v_cell = floor((MODEL_MATRIX * vec4(0.0, 0.5, 0.0, 1.0)).xyz + TO_CORNER);
	v_mat = int(INSTANCE_CUSTOM.x + 0.5);
}

// The picture's place on a face, from the side the face looks to most: upright on walls,
// never mirrored. The same as the editor's preview (VoxelCharacterMaker, block_look.gd).
vec2 project_dominant(vec3 p, vec3 n) {
	// A 45 degree face is a tie, which rounding would settle differently from one turn of
	// a block to the next: up wins, then x.
	vec3 a = abs(n) + vec3(0.001, 0.002, 0.0);
	if (a.y >= a.x && a.y >= a.z) {
		return vec2(p.x, n.y > 0.0 ? p.z : -p.z);
	}
	if (a.x >= a.z) {
		return vec2(n.x > 0.0 ? -p.z : p.z, -p.y);
	}
	return vec2(n.z > 0.0 ? p.x : -p.x, -p.y);
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// The material's color here, and how solid it is.
vec4 block_color() {
	bool on_block = mat_uv_object[v_mat] > 0.5;
	vec2 uv = project_dominant(on_block ? v_object_pos : v_world_pos,
			on_block ? v_object_normal : v_world_normal) * mat_uv_scale[v_mat];
	vec4 color = texture(mat_albedo, vec3(uv, float(v_mat)));
	float shade = hash13(v_cell);
	if (merged) {                                 // far off, where blocks are smaller than a dot, the middle one
		vec3 dots = fwidth(v_world_pos);
		shade = mix(hash13(floor(v_world_pos - v_world_normal * 0.5)), 0.5, smoothstep(0.3, 1.0, max(dots.x, dots.z)));
	}
	color.rgb *= mix(1.0, 0.88 + 0.24 * shade, mat_variation[v_mat]);
	return color;
}

// How much daylight there is before this face.
float daylight() {
	vec3 cell = floor(v_world_pos + v_world_normal * 0.1) - voxel_sky_from;
	bool inside = all(greaterThanEqual(cell, vec3(0.0))) && all(lessThan(cell, voxel_sky_size));
	float sky = inside ? texelFetch(voxel_sky, ivec3(cell), 0).r : step(0.0, v_world_pos.y);
	return mix(1.0, sky, voxel_dark);
}

// 0 to 1 in even steps, each with a soft edge.
float in_steps(float value, float steps) {
	float x = value * steps;
	float aa = clamp(fwidth(x), 0.001, 0.45);
	return clamp((floor(x) + smoothstep(0.5 - aa, 0.5 + aa, fract(x))) / steps, 0.0, 1.0);
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	// Quantize into bands, but anti-alias the band edges so tiny normal
	// changes on rough voxel surfaces don't flicker between bands.
	float stepped = in_steps(ndl, float(bands));
	// Cast shadows snap toward the shadow band with a soft edge.
	float shadow = smoothstep(0.25, 0.75, ATTENUATION);
	float s = stepped * shadow;
	if (LIGHT_IS_DIRECTIONAL) {                   // the sun, and the sky with it
		vec3 shade = mix(shadow_tint * (1.0 - shadow_strength), lit_tint, s);
		shade = max(shade * voxel_day_left, NO_LIGHT);
		DIFFUSE_LIGHT += ALBEDO * mix(NO_LIGHT, shade, v_sky);
	} else {                                      // a lamp: in bands too, out to where it ends
		float near = in_steps(min(sqrt(ATTENUATION) * (0.5 + 0.5 * ndl), 1.0), 6.0) * step(0.001, ndl);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR / PI * near * near;
	}
}

// light() multiplies by ALBEDO, and Godot multiplies by it again after, so a color is
// drawn squared. This undoes one of the two, and light() stays as it is.
vec3 for_light(vec3 color) {
	return sqrt(color);
}

// How much the cutaway leaves of a block here: 1 all of it, 0 nothing. The soft one, in
// play, thins walls and all but clears ceilings and roofs; the hard one, the editor's
// floor slice, removes, with a dither at the edge of its reach.
float cutaway_left(vec2 pixel) {
	if (voxel_cutaway < 0.001 || v_world_pos.y <= voxel_cut_height + 0.01) {
		return 1.0;
	}
	float dist = distance(v_world_pos.xz - TO_CORNER.xz, voxel_player_pos.xz);
	float factor = (1.0 - smoothstep(voxel_cut_radius, voxel_cut_radius + 4.0, dist)) * voxel_cutaway;
	if (voxel_cut_soft > 0.5) {
		return mix(1.0, abs(v_world_normal.y) > 0.5 ? 0.06 : 0.35, factor);
	}
	return factor > 0.999 || ign(pixel) < factor ? 0.0 : 1.0;
}
