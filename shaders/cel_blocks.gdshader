shader_type spatial;
// depth_prepass_alpha keeps mostly-opaque translucent surfaces self-occluding
// correctly instead of showing their own back faces through the front.
render_mode specular_disabled, ambient_light_disabled, depth_prepass_alpha;

#include "cel_blocks.gdshaderinc"

void fragment() {
	float alpha = 1.0;
	if (is_water && voxel_water_reveal > 0.001) {
		alpha = mix(1.0, 0.45, voxel_water_reveal);
	}
	if (cutaway_affected && voxel_cutaway > 0.001) {
		vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		if (wp.y > voxel_cut_height + 0.01) {
			float dist = distance(wp.xz, voxel_player_pos.xz);
			float factor = (1.0 - smoothstep(voxel_cut_radius, voxel_cut_radius + 4.0, dist)) * voxel_cutaway;
			if (factor > 0.001) {
				if (voxel_cut_soft > 0.5) {
					// translucent cutaway: horizontal cover (ceilings, roofs,
					// canopies) fades almost out; vertical walls stay readable
					float ny = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
					float target = ny > 0.5 ? 0.06 : 0.35;
					alpha = min(alpha, mix(1.0, target, factor));
				} else if (factor > 0.999 || ign(FRAGCOORD.xy) < factor) {
					// editor floor slice: hard removal, dithered only at the
					// radius fringe
					discard;
				}
			}
		}
	}
	if (use_texture) {
		ALBEDO = texture(albedo_tex, UV).rgb;
	} else {
		ALBEDO = use_vertex_color ? COLOR.rgb : albedo;
	}
	ALPHA = alpha;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
