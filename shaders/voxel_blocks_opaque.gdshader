shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Solid and cutout blocks, in the opaque pipeline. The soft cutaway needs
// voxel_blocks_soft, which MaterialRegistry.set_translucent_pipeline puts in its place.

#include "res://shaders/voxel_blocks.gdshaderinc"

void fragment() {
	// in a mine what is cut away still keeps the sun out
	if (!(IN_SHADOW_PASS && voxel_dark > 0.0) && voxel_cut_soft < 0.5 && cutaway_left(FRAGCOORD.xy) < 0.5) {
		discard;
	}
	vec4 color = block_color();
	if (cutout && color.a < 0.5) {
		discard;
	}
	v_sky = daylight();
	ALBEDO = for_light(color.rgb);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
