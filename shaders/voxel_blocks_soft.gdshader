shader_type spatial;
// depth_prepass_alpha keeps mostly-opaque translucent surfaces self-occluding
// correctly instead of showing their own back faces through the front.
render_mode specular_disabled, ambient_light_disabled, depth_prepass_alpha;
// voxel_blocks_opaque in the see-through pipeline, for the soft cutaway.

#include "res://shaders/voxel_blocks.gdshaderinc"

void fragment() {
	float left = cutaway_left(FRAGCOORD.xy);
	vec4 color = block_color();
	if (left <= 0.0 || (cutout && color.a < 0.5)) {
		discard;
	}
	v_sky = daylight();
	ALBEDO = for_light(color.rgb);
	ALPHA = left;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
