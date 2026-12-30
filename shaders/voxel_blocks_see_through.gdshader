shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, depth_draw_never;
// See-through blocks (water), second of two: as solid as their picture says, and less so
// while the player is under water.

#include "res://shaders/voxel_blocks.gdshaderinc"

void fragment() {
	float left = cutaway_left(FRAGCOORD.xy);
	if (left <= 0.0) {
		discard;
	}
	vec4 color = block_color();
	v_sky = daylight();
	ALBEDO = for_light(color.rgb);
	ALPHA = min(mix(color.a, min(color.a, 0.45), voxel_water_reveal), left);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
