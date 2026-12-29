shader_type spatial;
// Placement preview: the block in full color, unshaded and see-through, so
// it reads unmistakably as a "ghost" of what will be placed.
render_mode unshaded, cull_disabled;

#include "res://shaders/voxel_blocks.gdshaderinc"

uniform float alpha : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	vec4 color = block_color();
	if (color.a < 0.5) {
		discard;
	}
	ALBEDO = color.rgb;
	ALPHA = alpha;
}
