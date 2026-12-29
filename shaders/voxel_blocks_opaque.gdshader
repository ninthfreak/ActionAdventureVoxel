shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Solid blocks, in the opaque pipeline. Not used by the game yet: phase 1, step 1
// (docs/INTEGRATION.md); tools/block_shader_test.gd checks it.

#include "res://shaders/voxel_blocks.gdshaderinc"

void fragment() {
	// The editor's hard floor slice, as in cel_blocks_opaque.gdshader.
	if (cutaway_affected && voxel_cutaway > 0.001 && voxel_cut_soft < 0.5) {
		vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		if (wp.y > voxel_cut_height + 0.01) {
			float dist = distance(wp.xz, voxel_player_pos.xz);
			float factor = (1.0 - smoothstep(voxel_cut_radius, voxel_cut_radius + 4.0, dist)) * voxel_cutaway;
			if (factor > 0.999 || (factor > 0.001 && ign(FRAGCOORD.xy) < factor)) {
				discard;
			}
		}
	}
	ALBEDO = for_light(block_color().rgb);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
