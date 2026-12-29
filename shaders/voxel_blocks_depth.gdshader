shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_always;
// See-through blocks, first of two: draws nothing, but marks how near they are, so that
// voxel_blocks_see_through after it draws only the nearest face.

#include "res://shaders/voxel_blocks.gdshaderinc"

void fragment() {
	if (cutaway_left(FRAGCOORD.xy) < 0.99) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
