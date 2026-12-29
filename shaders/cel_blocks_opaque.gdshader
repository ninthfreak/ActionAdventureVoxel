shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Opaque-pipeline twin of cel_blocks.gdshader. Blocks run on this shader by
// default (full early-Z, no transparent pass); BlockRegistry hot-swaps the
// shared material to cel_blocks.gdshader only while a translucent cutaway or
// water reveal is active.

#include "cel_blocks.gdshaderinc"

void fragment() {
	// editor hard floor slice (voxel_cut_soft == 0) works in the opaque
	// pipeline via discard; the soft translucent cutaway is handled by the
	// cel_blocks shader after the pipeline swap.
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
	if (use_texture) {
		ALBEDO = texture(albedo_tex, UV).rgb;
	} else {
		ALBEDO = use_vertex_color ? COLOR.rgb : albedo;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
