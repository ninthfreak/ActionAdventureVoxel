shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Solid and cutout blocks, in the opaque pipeline. The soft cutaway needs
// voxel_blocks_soft, which MaterialRegistry.set_translucent_pipeline puts in its place.

#include "res://shaders/voxel_blocks.gdshaderinc"

void fragment() {
	if (voxel_cut_soft < 0.5 && cutaway_left(FRAGCOORD.xy) < 0.5) {
		discard;
	}
	vec4 color = block_color();
	if (cutout && color.a < 0.5) {
		discard;
	}
	ALBEDO = for_light(color.rgb);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
