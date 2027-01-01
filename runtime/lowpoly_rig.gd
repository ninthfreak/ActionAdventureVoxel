@tool
class_name LowpolyRig
extends Node3D

## A low-poly character as Godot draws it: one skin that bends at its joints (SPEC.md section 0).
##
## A Skeleton3D has a bone for each of the seventeen parts, at the part's pivot, each under its parent. The figure is one
## skinned mesh: every corner follows the parts its weights name, in those shares (plain blended skinning, which is
## what the body files were made for). Posing turns the bones; nothing is rebuilt. A pose is the game's
## (runtime/poses.gd): part name -> Euler angles in degrees, in Godot space.
##
## The rig's origin is at the figure's feet on the ground. The rig is drawn at the figure's scale (LowpolyFigure.scale,
## the character's: LowpolyAssembler.scale_of), evenly, about that origin: its own `scale` is set to it, and
## everything below works in the figure's own size, as the files have it.
##
## (The figure's feet stay on the ground and its parts keep their shape in every pose, since the scale is the same
## on every axis.)
##
## The head (LowpolyFigure.head_scale: 0.9, the child's 0.81) is drawn smaller by its bone's scale, about its pivot; a
## ponytail's bones are the head's children and follow. Long hair's bones follow the chest, so they are scaled too,
## about the head's pivot (_hair_origin): hair made at full size hangs at the head's size. LowpolyPose.transforms
## does the same in full precision.
##
## The rig's origin is at the figure's feet on the ground. A pose that stands on the ground (its "ground" value,
## LowpolyPose.drop) lowers the whole skeleton until the lowest foot is there: a crouch lowers the hips instead of
## lifting the feet.
##
## Hanging cloth (skirts, capes: LowpolyCloth) is a second skinned mesh on the same skeleton: laid once standing, it
## follows the body and the cloth bones (LowpolyPose), which the skeleton has too and which every pose turns. Nothing
## is worked out per pose but those nine turns, so a pose costs the same with cloth as without.
##
## Two kinds of polygon are meshes of their own on the same skeleton, made as the figure's is (_make_mesh): what is
## see-through (a lens: glass_instance, drawn over the rest), and what a picture is drawn on (the front of a
## full-face mask under a painted texture: picture_instance, the same shader with the picture laid over each
## polygon's own color).
##
## Shading: smooth (shade blended across the polygons from corner to corner, the way 1990s 3D games lit their
## models; the polygons show in the outline) or flat (every polygon one shade). Smooth is the default for the time
## being (owner, 2026-12, after seeing flat, smooth and five between side by side: "it's hard to not pick G"); flat
## stays to choose.
##
## Light: two kinds (world_light). The editor's and a portrait's is the review sheets' even studio light, fixed to the
## camera, so that a figure is shown there as lowpoly/sheets.py draws it. In the game a character takes the world's
## light, Godot's own lights and shadows (LIT_CODE; owner, 2026-12: "Build A, smooth").

signal rebuilt

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, CULL_MODE;
PICTURE_UNIFORM
// Vertex colors are the game's colors as they are, lit as the review sheets light them, and shown as they are.
SRGB_TO_LINEAR
STUDIO

// The mesh's normals already say flat or smooth (LowpolyRig._make_mesh); they bend with the skin.
void fragment() {
	// hanging cloth is seen from both sides (the inside of a skirt, a cape from in front): its inside is lit as the
	// side it is, for Godot turns NORMAL over there itself (cull_disabled)
	float light = studio(normalize(NORMAL), VIEW_MATRIX);
	// A vertex color with no alpha marks a polygon drawn in its own color, untouched by the light: the eye's
	// white, iris, pupil and lash line, in their own colors. Nothing here writes ALPHA, so all of it is opaque.
	if (COLOR.a < 0.5) {
		light = 1.0;
	}
	ALBEDO = shown(clamp(PICTURE_COLOR * light, vec3(0.0), vec3(1.0)));
}
"""

## The studio's light on a side that faces `n` (as the camera sees it), 0 to 1. lowpoly/picture.py: a key light from the
## upper left, a soft fill from the right, a little from above.
const STUDIO := """
float studio(vec3 n, mat4 view) {
	vec3 key = normalize(vec3(-0.45, 0.55, 0.7));
	vec3 fill = normalize(vec3(0.6, 0.1, 0.75));
	vec3 up = normalize((view * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	return 0.34 + 0.52 * clamp(dot(n, key), 0.0, 1.0) + 0.16 * clamp(dot(n, fill), 0.0, 1.0)
		+ 0.06 * clamp(dot(n, up), 0.0, 1.0);
}
"""

## In the world's light (world_light): Godot's lights and the shadows cast on the figure, blended smoothly over the
## polygons. A sun (a DirectionalLight3D) takes a color from its shade, cool and SHADE as bright, to its light: the
## shade the game's blocks have (its cel_blocks shaders, which go from it to the light in bands), so that a figure stands
## in the picture they make. The shade has a little of the studio's light in it (STUDIO, SHAPE of it: owner, 2026-12:
## "Add shape in shade"), or a figure out of the sun would be flat patches of color. The sun's own color is the only warmth (the blocks have it written in their shader). A lamp
## (OmniLight3D, SpotLight3D) adds its own light, fading with distance. With no light in the scene figures are black: the
## environment's ambient light is left out, as it is for the blocks. The eyes (a vertex color with no alpha) are not shaded by which way they face, but go dim and are
## tinted with the light, so they do not glow at night.
## LIGHT_COLOR has the light's strength in it, times PI; what light() gives is multiplied by ALBEDO afterwards.
const LIT_CODE := """
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, CULL_MODE;
PICTURE_UNIFORM
varying flat float shaded;
varying float shape;
SRGB_TO_LINEAR
STUDIO
const float SHAPE = 0.6;

void vertex() {
	shaded = COLOR.a;
}

void fragment() {
	ALBEDO = shown(PICTURE_COLOR);
	shape = shaded < 0.5 ? 1.0 : mix(1.0, studio(normalize(NORMAL), VIEW_MATRIX), SHAPE);
}
LIT_BY
"""
const LIT_BY := """
const vec3 SHADE_TINT = vec3(0.57, 0.67, 1.0);
const float SHADE = 0.65;

void light() {
	float facing = shaded < 0.5 ? 1.0 : clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 got = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		got *= mix(SHADE_TINT * SHADE * shape, vec3(1.0), facing * smoothstep(0.25, 0.75, ATTENUATION));
	} else {
		got *= facing * ATTENUATION;
	}
	DIFFUSE_LIGHT += got;
}
"""

## The same, for the polygons a picture is drawn on (a full-face mask's front under a painted texture, MaskPaint):
## the picture's pixel over the polygon's own color, lit as the rest. Each pixel is one flat color with hard edges
## close up (nearest); far off, where many pixels fall in one of the screen's, their mix (mipmaps), so a thin line
## neither flickers nor drops out as the figure moves. The picture's bare pixels are see-through black, so a mix of
## pixels is its color times how much of it is painted: the polygon's color shows through the rest.
const PICTURE_UNIFORM := "uniform sampler2D picture : filter_nearest_mipmap, repeat_disable;"
const PICTURE_COLOR := "(COLOR.rgb * (1.0 - texture(picture, UV).a) + texture(picture, UV).rgb)"

## The same, for what a symbol on clothes is drawn on (ClothSymbols): one paint, as much of it as the drawing says, on the
## outside of the cloth. Past the picture's edge there is none, though a drawing go right up to it.
const SYMBOL_UNIFORM := """uniform sampler2D picture : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 paint;
float painted(vec2 at, float drawn) {
	vec2 in_it = step(vec2(0.0), at) * step(at, vec2(1.0));
	return drawn * in_it.x * in_it.y;
}
""" + DETAILS
const SYMBOL_COLOR := "mix(sewn(COLOR.rgb, UV2), paint, FRONT_FACING ? painted(UV, texture(picture, UV).a) : 0.0)"

## What is sewn on clothes (ClothDetails), drawn from a few values under the symbols: where on the garment a pixel is, across
## from its middle and down from the top of the chest, of the hips (+ HIPS_FROM) or of the thigh (+ THIGH_FROM). Each edge is
## as soft as a pixel is wide, so a thin line fades with distance and does not flicker.
const DETAILS := """
uniform vec3 closing_paint;
uniform vec3 pocket_paint;
uniform int closing = 0;
uniform int pockets = 0;
float within(float d) {
	return clamp(0.5 - d / max(fwidth(d), 1e-5), 0.0, 1.0);
}
float off_box(vec2 p, vec2 half_size) {
	vec2 d = abs(p) - half_size;
	return max(d.x, d.y);
}
// a pocket round its middle: its seam, and its flap along the top
float patch_pocket(vec2 p, vec2 half_size, float flap) {
	float seam = within(abs(off_box(p, half_size)) - 0.09);
	float top = within(off_box(p + vec2(0.0, half_size.y - flap), vec2(half_size.x + 0.09, flap)));
	return max(seam, top);
}
vec3 sewn(vec3 cloth, vec2 at) {
	if (at.y < -50.0) {
		return cloth;
	}
	bool thigh = at.y > 150.0;
	bool hips = !thigh && at.y > 50.0;
	float down = at.y - (thigh ? 200.0 : hips ? 100.0 : 0.0);
	float x = abs(at.x);
	float on = 0.0;
	if (!thigh && !hips && (pockets & 1) != 0) {
		on = patch_pocket(vec2(x - 2.6, down - 4.2), vec2(1.2, 1.6), 0.4);
	} else if (hips && (pockets & 2) != 0) {
		float along = clamp((down - 0.9) / 2.6, 0.0, 1.0);
		on = within(max(abs(x - 3.1 - 0.9 * along) - 0.17, abs(down - 2.2) - 1.3));
	} else if (thigh && (pockets & 4) != 0) {
		on = patch_pocket(vec2(at.x, down - 2.8), vec2(1.35, 1.5), 0.4);
	}
	vec3 out_color = mix(cloth, pocket_paint, on);
	if (!thigh && closing == 1) {
		out_color = mix(out_color, cloth * 0.72, within(x - 0.42));
		out_color = mix(out_color, closing_paint, within(x - 0.15));
	} else if (!thigh && closing == 2) {
		out_color = mix(out_color, cloth * 0.72, within(abs(at.x - 0.62) - 0.07));
		// between the folds: five down the chest, one at the waist and one on the hips
		float next = hips ? min(abs(down - 0.5), abs(down - 2.8)) : abs(down - 1.25 - 1.95 * clamp(round((down - 1.25) / 1.95), 0.0, 4.0));
		out_color = mix(out_color, closing_paint, within(length(vec2(at.x, next)) - 0.32));
	}
	return out_color;
}"""

## The figure shown. After a change of face alone (show_face) it is made again only when somebody asks for it: a blink
## in play needs only the face's mesh.
var figure: LowpolyFigure = null:
	get:
		if _face_later.is_valid():
			var make := _face_later
			_face_later = Callable()
			_figure = make.call()
		return _figure
	set(value):
		_face_later = Callable()
		_figure = value
## the figure as it was last made: all but its face is as it is now (body_figure)
var _figure: LowpolyFigure = null
var _face_later := Callable()
var _given: Dictionary = {}         ## the meshes build() was given, while it builds
var skeleton: Skeleton3D = null
var mesh_instance: MeshInstance3D = null
## the hanging cloth (null when the figure has none): skinned like the body
var cloth_instance: MeshInstance3D = null
## see-through polygons (clear or tinted lenses; null when the figure has none): skinned like the body, drawn after it
var glass_instance: MeshInstance3D = null
## The eyes, lids, brows and mouth, as a mesh of their own: another face is another mesh here (show_face). Null with none.
var face_instance: MeshInstance3D = null
## The hands, open or closed, as a mesh of their own: a hand closes on something without the body being made again.
var hands_instance: MeshInstance3D = null
## What is held and carried: Godot's BoneAttachment3D on the bone it rides, with the item's mesh under it, one mesh for
## everybody who holds that item in those colors (_item_meshes); what glows, what is see-through and the light it gives
## under that.
var hung_items: Array[BoneAttachment3D] = []
## the polygons a picture is drawn on (a painted full-face mask's front; null when the figure has none): skinned like
## the body, in a material of its own that holds the picture
var picture_instance: MeshInstance3D = null
## the polygons of clothes that symbols are on (null with none): a surface for each picture in each paint
var symbol_instance: MeshInstance3D = null
## that cloth in the current pose: [[polygon (flat points, asset units, posed), color], ...], worked out in full
## precision when asked (picking, checks), not for drawing
var laid_cloth: Array:
	get:
		_read()
		if _laid_stale:
			_laid = []
			if figure != null:
				for pair in LowpolyCloth.lay_all(figure, _pose):
					var cloth: LowpolyCloth = pair[0]
					for made in pair[1]:
						_laid.append([made[0], cloth.colors.get(String(made[1]), Color.MAGENTA)])
			_laid_stale = false
		return _laid
var flat_shading := false: set = set_flat_shading          ## smooth by default (see the top of this file)
## Hair swings: a ponytail's two bones lag behind the head as it moves and settle, and so do the two of shoulder-length
## or long hair behind the chest (Godot's SpringBoneSimulator3D, one chain for each). Off, the hair turns with the head
## and the chest as everything else does. Set before build().
var swing := true
## the spring, under the skeleton; null with nothing to swing or swing off
var hair_spring: SpringBoneSimulator3D = null
## How a ponytail swings (owner, 2026-12: "The ponytail movement looks really good"): how strongly it returns to
## hanging, how quickly its swing dies down, and how much it is pulled down.
const TAIL_STIFFNESS := 0.6
const TAIL_DRAG := 0.35
const TAIL_GRAVITY := 0.4
## How shoulder-length and long hair swing: stiffer and slower than a ponytail, as a sheet lying on the back. (With the
## ponytail's values, long hair stood out behind a walk nearly level, like a board.)
const HANG_STIFFNESS := 2.0
const HANG_DRAG := 0.5
const HANG_GRAVITY := 0.4

var _material: ShaderMaterial = null
## the same, drawn from both sides: for hanging cloth, whose inside shows (lowpoly/picture.py draws it so too)
var _cloth_material: ShaderMaterial = null
## What moves the bones now, while a clip plays (RigAnimator): the pose is then read back from them, only when somebody
## asks. Null: the pose is what apply_pose_values was given.
var driver: RigAnimator = null
var _read_at: Array = []            ## the clip and the moment the bones were last read back at (_read)
var _pose: Dictionary = {}:
	get:
		_read()
		return _pose
## the pose as it was given, before with_held: what a rebuild starts from (a grip let go does not stay on the arms)
var _raw_pose: Dictionary = {}:
	get:
		_read()
		return _raw_pose
## how far the current pose lowers the figure, in the asset files' units (LowpolyPose.drop)
var _drop := 0.0:
	get:
		_read()
		return _drop
## the bare feet at rest (LowpolyPose.feet), for standing on the ground
var _feet: Dictionary = {}
var _bone: Dictionary = {}          ## part or cloth bone -> bone index
var _key: Array = []                ## what the skeleton was made from (_skeleton_key)
var _hair: Array = []               ## where its hair's bones are (LowpolyFigure.tail, .hang)
var _laid: Array = []
var _laid_stale := true
## The figure's corners as posed, in Godot space: worked out when first asked for, and again after the figure or the
## pose changes (the pointer asks at every move while a garment is being painted on).
var _posed := PackedVector3Array()
var _highlight: MeshInstance3D = null
## The regions lit up (highlight), and how many polygons that is.
var highlighted: Array = []
var highlight_polygons := 0
const HIGHLIGHT_LIFT := 0.004            ## how far the highlight stands off the surface, in meters


func _init() -> void:
	_material = _make_material("cull_back")
	_cloth_material = _make_material("cull_disabled")


## See-through polygons, in their own colors over what is behind them (a polygon's `see_through`: how much of its
## color shows), seen from both sides, unlit. Mixed with what is behind as sRGB colors are mixed (the way the
## Compatibility renderer blends, which is how the lenses were chosen): Forward+ blends in linear light, which leaves
## a tint paler, so there the shader reads what is behind (the opaque figure, as the screen has it) and mixes it
## itself. One thing that costs: a lens does not show through another lens behind it (only seen from the side).
const GLASS_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D behind : hint_screen_texture, filter_nearest;
SRGB_TO_LINEAR

vec3 as_srgb(vec3 c) {
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - vec3(0.055), c * 12.92, lessThan(c, vec3(0.0031308)));
}

void fragment() {
	if (OUTPUT_IS_SRGB) {
		ALBEDO = COLOR.rgb;
		ALPHA = COLOR.a;
	} else {
		vec3 back = as_srgb(clamp(texture(behind, SCREEN_UV).rgb, vec3(0.0), vec3(1.0)));
		ALBEDO = shown(mix(back, COLOR.rgb, COLOR.a));
		ALPHA = 1.0;
	}
}
"""


## The lens in the world's light: what is behind it has its light already; the lens's own color takes the light on it.
## In full light it is what GLASS_SHADER draws.
const LIT_GLASS := """
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, shadows_disabled, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D behind : hint_screen_texture, filter_nearest;
varying flat float shaded;
varying float shape;
SRGB_TO_LINEAR

vec3 as_srgb(vec3 c) {
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - vec3(0.055), c * 12.92, lessThan(c, vec3(0.0031308)));
}

void vertex() {
	shaded = 0.0;
}

void fragment() {
	shape = 1.0;
	vec3 back = texture(behind, SCREEN_UV).rgb;
	if (!OUTPUT_IS_SRGB) {
		back = as_srgb(clamp(back, vec3(0.0), vec3(1.0)));
	}
	vec3 through = to_linear(back * (1.0 - COLOR.a));
	vec3 own = max(to_linear(mix(back, COLOR.rgb, COLOR.a)) - through, vec3(0.0));
	EMISSION = OUTPUT_IS_SRGB ? as_srgb(through) : through;
	ALBEDO = OUTPUT_IS_SRGB ? as_srgb(own) : own;
	ALPHA = 1.0;
}
LIT_BY
"""


## The game's colors are sRGB values, as a color picker and lowpoly/picture.py give them. The project renders with
## Forward+ (owner, 2026-12), which lights in linear light and turns the picture into sRGB at the end, so a color is
## turned into linear light before it is drawn; the Compatibility renderer draws in sRGB and takes it as it is
## (OUTPUT_IS_SRGB: Godot itself falls back to it where there is no Vulkan). Either way the screen shows the color
## given. (StandardMaterial3D does the same for its vertex colors with vertex_color_is_srgb, and for albedo_color.)
const SRGB_TO_LINEAR := """
vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

vec3 shown(vec3 c) {
	if (OUTPUT_IS_SRGB) {
		return c;
	}
	return to_linear(c);
}
"""


## The world's light falls on the figure (Godot's lights and shadows), or the studio's, the same wherever it stands. Off
## for the editor and for portraits; GameCharacter turns it on.
var world_light := false:
	set(on):
		if on == world_light:
			return
		world_light = on
		_material = _make_material("cull_back", on)
		_cloth_material = _make_material("cull_disabled", on)
		for node: MeshInstance3D in [mesh_instance, hands_instance, face_instance]:
			if node != null:
				node.material_override = _material
		if _figure != null:
			_put_items(_figure.hung)                 # their materials, and the light they give, which is the world's
		if cloth_instance != null:
			cloth_instance.material_override = _cloth_material
		if picture_instance != null:
			picture_instance.material_override = _picture_material(_figure.mask_picture, on)
		if symbol_instance != null:
			for i in symbol_instance.mesh.get_surface_count():
				symbol_instance.mesh.surface_set_material(i, _symbol_material(_symbols_shown[i][0], _symbols_shown[i][1], on))
		if glass_instance != null:
			glass_instance.material_override = _glass_material(on)


## One of each shader, shared by every rig: none has settings of its own but the picture's.
static var _shared := {}


static func _shader(kind: String, code: String, lit: bool) -> Shader:
	var key := "%s %s" % [kind, lit]
	if not _shared.has(key):
		var shader := Shader.new()
		shader.code = code.replace("SRGB_TO_LINEAR", SRGB_TO_LINEAR).replace("LIT_BY", LIT_BY)\
			.replace("STUDIO", STUDIO)
		_shared[key] = shader
	return _shared[key]


static func _shared_material(shader: Shader) -> ShaderMaterial:
	if not _shared.has(shader):
		var m := ShaderMaterial.new()
		m.shader = shader
		_shared[shader] = m
	return _shared[shader]


static func _glass_material(lit: bool = false) -> ShaderMaterial:
	return _shared_material(_shader("glass", LIT_GLASS if lit else GLASS_SHADER, lit))


## What glows: its own color, whatever light there is.
const GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;
SRGB_TO_LINEAR

void fragment() {
	ALBEDO = shown(COLOR.rgb);
}
"""


static func _glow_material() -> ShaderMaterial:
	return _shared_material(_shader("glow", GLOW_SHADER, false))


static func _make_material(cull: String, lit: bool = false) -> ShaderMaterial:
	return _shared_material(_shader(cull, (LIT_CODE if lit else SHADER_CODE).replace("CULL_MODE", cull)
		.replace("PICTURE_UNIFORM", "").replace("PICTURE_COLOR", "COLOR.rgb"), lit))


## The pictures drawn on figures, as textures: one for each painted texture in use, shared by every rig that shows it
## (a crowd in one mask). [[the painted texture, its texture]]; the oldest is dropped past PICTURES_KEPT.
static var _pictures: Array = []
const PICTURES_KEPT := 16


## A painted texture (MaskPaint) as a texture to draw: its pixels as they are, with mipmaps.
static func picture_texture(paint: Dictionary) -> ImageTexture:
	for i in _pictures.size():
		if _pictures[i][0] == paint:
			var found: Array = _pictures.pop_at(i)
			_pictures.append(found)
			return found[1]
	var image := MaskPaint.picture(paint)
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_pictures.append([paint.duplicate(true), texture])
	if _pictures.size() > PICTURES_KEPT:
		_pictures.pop_front()
	return texture


## A material that draws `paint` on its polygons: the shader is shared, the material holds the picture.
static func _picture_material(paint: Dictionary, lit: bool = false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("picture", (LIT_CODE if lit else SHADER_CODE).replace("CULL_MODE", "cull_back")
		.replace("PICTURE_UNIFORM", PICTURE_UNIFORM).replace("PICTURE_COLOR", PICTURE_COLOR), lit)
	m.set_shader_parameter("picture", picture_texture(paint))
	return m


## The materials symbols and what is sewn on clothes are drawn with, each shared by everybody who wears the same: [look, cull,
## lit] -> material. Past this many, all are let go and made again as they are asked for.
static var _symbol_materials := {}
const SYMBOLS_KEPT := 256


## `look`: what is drawn on the cloth (_look_of).
static func _symbol_material(look: Array, cull: String, lit: bool) -> ShaderMaterial:
	var s: Dictionary = look[0]
	var d: Dictionary = look[1]
	var key := [_look_key(look), cull, lit]
	if not _symbol_materials.has(key):
		if _symbol_materials.size() >= SYMBOLS_KEPT:
			_symbol_materials.clear()
		var m := ShaderMaterial.new()
		m.shader = _shader("symbol " + cull, (LIT_CODE if lit else SHADER_CODE).replace("CULL_MODE", cull)
			.replace("PICTURE_UNIFORM", SYMBOL_UNIFORM).replace("PICTURE_COLOR", SYMBOL_COLOR), lit)
		if not s.is_empty():
			m.set_shader_parameter("picture", SignIcons.texture_from(s["png"]))
			m.set_shader_parameter("paint", Vector3(s["paint"].r, s["paint"].g, s["paint"].b))
		for each in ["closing", "pockets"] if not d.is_empty() else []:
			m.set_shader_parameter(each, d[each])
		for each in ["closing_paint", "pocket_paint"] if not d.is_empty() else []:
			m.set_shader_parameter(each, Vector3(d[each].r, d[each].g, d[each].b))
		_symbol_materials[key] = m
	return _symbol_materials[key]


## The symbol and the sewn details by their numbers on a figure (-1: none), as what is drawn: [the symbol, the details], {} for none.
static func _look_of(of: LowpolyFigure, symbol: int, detail: int) -> Array:
	return [of.symbols[symbol] if symbol >= 0 else {}, of.details[detail] if detail >= 0 else {}]


## What makes one look another: not where on a body it is, or on whose clothes.
static func _look_key(look: Array) -> Array:
	return [look[0].get("drawing"), look[0].get("paint"), look[1].get("closing"), look[1].get("pockets"), look[1].get("closing_paint"),
		look[1].get("pocket_paint")]


var _symbols_shown: Array = []                   ## [[a look, cull], ...], one for each surface


## The mesh of what symbols are on, its materials on its surfaces; null with none.
func _symbol_mesh() -> ArrayMesh:
	var surfaces: Array = _given[SYMBOLS] if not _given.is_empty() else _symbol_surfaces(_figure, flat_shading)
	_symbols_shown = surfaces.map(func(one: Array) -> Array: return [one[0], one[1]])
	if surfaces.is_empty():
		return null
	var mesh := ArrayMesh.new()
	for i in surfaces.size():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surfaces[i][2])
		mesh.surface_set_material(i, _symbol_material(surfaces[i][0], surfaces[i][1], world_light))
	return mesh


## Flat or smooth: the normals change, so the mesh is made again (it is under a thousand triangles).
func set_flat_shading(on: bool) -> void:
	if on == flat_shading:
		return
	flat_shading = on
	if figure != null and mesh_instance != null:
		mesh_instance.mesh = _make_mesh()
		if cloth_instance != null:
			cloth_instance.mesh = _make_cloth_mesh()
		if picture_instance != null:
			picture_instance.mesh = _make_mesh(PICTURED)
		if symbol_instance != null:
			symbol_instance.mesh = _symbol_mesh()
		if hands_instance != null:
			hands_instance.mesh = _make_mesh(HANDS)
		if face_instance != null:
			face_instance.mesh = _make_mesh(FACE)


func material() -> ShaderMaterial:
	return _material


## Replace the whole figure, in this pose (part -> degrees), or in the pose it had. A figure whose bones stand where
## the last one's did (a new face, a blink, something else in a hand, other clothes on the same body) keeps the
## skeleton: what the game hung on a bone stays on it, the hair swings on, and only the meshes are made again.
## While a clip plays, `pose` is left aside: the clip goes on (RigAnimator).
## `given`: the figure's meshes worked out already (meshes_of); {} works them out here.
func build(p_figure: LowpolyFigure, pose: Variant = null, given: Dictionary = {}) -> void:
	_given = given if bool(given.get("flat", not flat_shading)) == flat_shading else {}
	_build(p_figure, pose)
	_given = {}


func _build(p_figure: LowpolyFigure, pose: Variant) -> void:
	if driver != null:
		_read()                                      # where the old figure is, before it is gone
	elif pose != null:
		_raw_pose = (pose as Dictionary).duplicate()
	var stood := [_figure.held_pose, _feet] if _figure != null else []
	figure = p_figure
	var key := _skeleton_key()
	if skeleton != null and _figure != null and key == _key:
		_rehang()
		_reskin()
		if pose != null or stood != [_figure.held_pose, _feet]:
			_pose_again()
		_given = {}
		rebuilt.emit()
		return
	_clear()
	_key = key
	scale = Vector3.ONE * (_figure.scale if _figure != null else 1.0)
	if _figure == null:
		return
	_feet = LowpolyPose.feet(_figure)
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	add_child(skeleton)
	for part in _bones():
		var i := skeleton.add_bone(part)
		_bone[part] = i
		var parent := _parent(part)
		if not parent.is_empty():
			skeleton.set_bone_parent(i, _bone[parent])
		skeleton.set_bone_rest(i, _rest_local(part))
	skeleton.reset_bone_poses()
	_hair = [_figure.tail, _figure.hang]
	_add_spring()

	var skin := Skin.new()
	for part in _bones():
		skin.add_named_bind(part, _rest_global(part).affine_inverse())
	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "Mesh"
	mesh_instance.mesh = _make_mesh()
	mesh_instance.material_override = _material
	add_child(mesh_instance)
	mesh_instance.skin = skin
	mesh_instance.skeleton = NodePath("../Skeleton")
	if not _figure.cloths.is_empty():
		LowpolyCloth.bind_all(_figure)
		cloth_instance = MeshInstance3D.new()
		cloth_instance.name = "Cloth"
		cloth_instance.mesh = _make_cloth_mesh()
		cloth_instance.material_override = _cloth_material
		add_child(cloth_instance)
		cloth_instance.skin = skin
		cloth_instance.skeleton = NodePath("../Skeleton")
	var pictured := _make_mesh(PICTURED)
	if pictured.get_surface_count() > 0 and not _figure.mask_picture.is_empty():
		picture_instance = MeshInstance3D.new()
		picture_instance.name = "Picture"
		picture_instance.mesh = pictured
		picture_instance.material_override = _picture_material(_figure.mask_picture, world_light)
		add_child(picture_instance)
		picture_instance.skin = skin
		picture_instance.skeleton = NodePath("../Skeleton")
	symbol_instance = _swap(null, "Symbols", _symbol_mesh(), null, skin)
	var glass := _make_mesh(GLASS)
	if glass.get_surface_count() > 0:
		glass_instance = MeshInstance3D.new()
		glass_instance.name = "Glass"
		glass_instance.mesh = glass
		glass_instance.material_override = _glass_material(world_light)
		add_child(glass_instance)
		glass_instance.skin = skin
		glass_instance.skeleton = NodePath("../Skeleton")
	_put_hands(_make_mesh(HANDS))
	_put_items(_figure.hung)
	_put_face(_make_mesh(FACE))
	_given = {}
	_pose_again()
	rebuilt.emit()


## Another face on the figure there is: its mesh (face_mesh), and what makes the whole figure with that face, called
## when somebody asks for `figure`. Nothing else is touched: not the bones, the clip or the other meshes. With no `later`
## (a passing blink) `figure` stays the one with the face it had.
func show_face(mesh: ArrayMesh, later: Callable = Callable()) -> void:
	_put_face(mesh)
	if not later.is_valid():
		return
	_face_later = later
	_posed = PackedVector3Array()                    # its corners are not the last face's


## The mesh of a face alone (LowpolyAssembler.face_alone), to show on this rig. To be kept and shown again.
func face_mesh(face: LowpolyFigure) -> ArrayMesh:
	return _mesh_of(_arrays_of(face, FACE, flat_shading))


## Something else in the hands or hung on the body (LowpolyAssembler.held_alone), with the hands' mesh for it
## (hands_mesh); `later` as for show_face. The body, the cloth and the face are not touched. The clip goes on, and is
## worked out again only where the arms now hold something otherwise.
func show_held(held: LowpolyFigure, hands: ArrayMesh, later: Callable) -> void:
	if driver != null:
		_read()                                      # where the arms are, before they let go
	if not highlighted.is_empty():
		highlight([])
	var stood := _figure.held_pose
	_figure.held_pose = held.held_pose
	_figure.hung = held.hung
	_put_hands(hands)
	_put_items(held.hung)
	_face_later = later
	_posed = PackedVector3Array()
	if stood != held.held_pose:
		_pose_again()
		rebuilt.emit()


## The mesh of a figure's hands alone. To be kept and shown again (show_held).
func hands_mesh(of: LowpolyFigure) -> ArrayMesh:
	return _mesh_of(_arrays_of(of, HANDS, flat_shading))


func _put_hands(mesh: ArrayMesh) -> void:
	hands_instance = _swap(hands_instance, "Hands", mesh if mesh.get_surface_count() > 0 else null, _material,
		mesh_instance.skin)


## What was lit or put out (set_lit), by the hand ("R", "L") or the carry spot ("hip_L") it is at. By itself an item that
## gives light is lit in a hand, and out where it hangs on the body. Out, it gives no light, and what glows of it is not
## drawn.
var _lit := {}
## Whether the light of an item in a hand casts shadows. The one who holds it casts none in it: the light is within reach
## of a big head, whose shadow would cut a beam in two. For that a figure holding a light is drawn on the layer
## ItemLight.OWN, which its own light leaves out of what casts.
var light_shadows := false:
	set(on):
		if on != light_shadows:
			light_shadows = on
			if _figure != null:
				_put_items(_figure.hung)


## Light what a hand ("R", "L") or a carry spot ("hip_L") holds, or put it out.
func set_lit(where: String, on: bool) -> void:
	if on == is_lit(where):
		return
	_lit[where] = on
	if _figure != null:
		_put_items(_figure.hung)


func is_lit(where: String) -> bool:
	return bool(_lit.get(where, where in [RegionMap.SIDE_LEFT, RegionMap.SIDE_RIGHT]))


## The lights of what it holds and carries, in the world's light: Godot's own.
func lights() -> Array[Light3D]:
	var out: Array[Light3D] = []
	for on in hung_items:
		for node in on.find_children("*", "Light3D", true, false):
			out.append(node as Light3D)
	return out


## The markers of a kind of point (ItemPoints) on what a hand or a carry spot holds: Array of Marker3D, each facing out
## (-Z), where they are this moment. They go when the item is put there anew (taken, aimed, lit): ask each time.
func points_of(kind: String, where: String) -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	out.assign((_points.get(where, {}) as Dictionary).get(kind, []))
	return out


var _points := {}                                    ## where -> {kind of point -> [Marker3D]}


func _put_items(hung: Array) -> void:
	for node in hung_items:
		node.free()
	hung_items = []
	_points = {}
	var casts := false
	for h: Dictionary in hung:
		var on := BoneAttachment3D.new()
		on.name = "Held_%d" % hung_items.size()
		skeleton.add_child(on)
		on.bone_name = String(h["part"])
		var shown := MeshInstance3D.new()
		shown.name = "Item"
		var made := _item_meshes(h)
		shown.mesh = made["mesh"]
		shown.material_override = _material
		shown.transform = _rest_global(String(h["part"])).affine_inverse() * _stands(h)
		on.add_child(shown)
		hung_items.append(on)
		var item: GarmentItem = h["item"]
		var lit := is_lit(String(h["where"]))
		var glows: Array[Node3D] = []
		if made["glow"] != null and lit:
			var glow := MeshInstance3D.new()
			glow.name = ItemLight.GLOW
			glow.mesh = made["glow"]
			glow.material_override = _glow_material()
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glow.position = made["glow_at"]
			shown.add_child(glow)
			glows.append(glow)
		if made["glass"] != null:
			var glass := MeshInstance3D.new()
			glass.name = "Glass"
			glass.mesh = made["glass"]
			glass.material_override = _glass_material(world_light and not (lit and not item.light.is_empty()))
			glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shown.add_child(glass)
		for kind in ItemPoints.KINDS:
			for p in ItemPoints.all_of(item, kind):
				var flip := Vector3(-1.0, 1.0, 1.0) if bool(h["mirrored"]) else Vector3.ONE
				var marker := Marker3D.new()
				marker.name = kind.capitalize()
				marker.position = FigureAxes.point_to_godot((p[0] as Vector3) * flip)
				var out := FigureAxes.point_to_godot((p[1] as Vector3) * flip) - FigureAxes.point_to_godot(Vector3.ZERO)
				marker.basis = Basis.looking_at(out, Vector3.UP if absf(out.normalized().y) < 0.9 else Vector3.BACK)
				shown.add_child(marker, true)
				var there: Dictionary = _points.get_or_add(String(h["where"]), {})
				(there.get_or_add(kind, []) as Array).append(marker)
		if world_light and lit and not item.light.is_empty():
			var light := ItemLight.make(item.light, light_shadows)
			var at := LightSettings.place_of(item.light)
			light.position = FigureAxes.point_to_godot(Vector3(-at.x, at.y, at.z) if bool(h["mirrored"]) else at)
			shown.add_child(light)
			ItemLight.flicker(String(item.light["flicker"]), light, glows, shown)
			if light_shadows:
				casts = true
	if casts or _on_holder:
		_on_holder = casts
		_set_layer()


var _on_holder := false                              ## drawn on the layer ItemLight.OWN


## Every mesh of the figure on the layer ItemLight.OWN while its own light casts shadows, else on the first, as they are made.
func _set_layer() -> void:
	for node in find_children("*", "MeshInstance3D", true, false):
		var shown := node as MeshInstance3D
		if shown.layers == (1 if _on_holder else ItemLight.OWN):
			shown.layers = ItemLight.OWN if _on_holder else 1


## Where an item stands on the figure at rest, as Godot moves the item's mesh there. (The mirror a left hand holds an
## item by is in the mesh: _item_arrays.)
static func _stands(h: Dictionary) -> Transform3D:
	var turned: PackedFloat64Array = h["turn"]
	if bool(h["mirrored"]):
		turned = Vec64.matmul(turned, PackedFloat64Array([-1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0]))
	var basis := godot_basis(turned)
	return Transform3D(basis, FigureAxes.point_to_godot(Vec64.to_vector3(h["at"])) - basis * FigureAxes.point_to_godot(Vector3.ZERO))


## The meshes of held items: [its parts, its colors, its finishes, mirrored] -> {"arrays": [what is plain, what glows,
## what is see-through], "glow_at": where the glow's mesh stands, "mesh", "glow", "glass": the meshes, null for none}.
## Under a lock: figures are built on more than one thread (FigureBuilder), where the arrays are worked out; the meshes
## are made when they are first shown.
static var _items := {}
static var _items_lock := Mutex.new()
const ITEMS_KEPT := 128


static func _item_made(h: Dictionary) -> Dictionary:
	var item: GarmentItem = h["item"]
	var key := [item.parts, h["colors"], item.finishes, h["mirrored"]]
	_items_lock.lock()
	var made: Dictionary = _items.get(key, {})
	_items_lock.unlock()
	if made.is_empty():
		var arrays: Array = []
		for finish in LightSettings.FINISHES:
			arrays.append(_item_arrays(item, h["colors"], h["mirrored"], finish))
		made = {"arrays": arrays, "glow_at": Vector3.ZERO}
		if not (arrays[1] as Array).is_empty():      # its glow shrinks and grows about the middle of its bottom
			var verts: PackedVector3Array = arrays[1][Mesh.ARRAY_VERTEX]
			var box := AABB(verts[0], Vector3.ZERO)
			for v in verts:
				box = box.expand(v)
			var base := box.position + Vector3(0.5 * box.size.x, 0.0, 0.5 * box.size.z)
			for k in verts.size():
				verts[k] -= base
			arrays[1][Mesh.ARRAY_VERTEX] = verts
			made["glow_at"] = base
		_items_lock.lock()
		if _items.size() >= ITEMS_KEPT:              # one being drawn in the editor is another at every step
			_items.clear()
		_items[key.duplicate(true)] = made
		_items_lock.unlock()
	return made


static func _item_meshes(h: Dictionary) -> Dictionary:
	var made := _item_made(h)
	if not made.has("mesh"):
		var arrays: Array = made["arrays"]
		made["glow"] = _mesh_of(arrays[1]) if not (arrays[1] as Array).is_empty() else null
		made["glass"] = _mesh_of(arrays[2]) if not (arrays[2] as Array).is_empty() else null
		made["mesh"] = _mesh_of(arrays[0])
	return made


## An item's polygons as it is made, each with its own corners and one shade (an item has no soft edges), turned over
## across its middle for the hand and hip that hold it mirrored.
## `finish`: only the parts whose color role is finished so (LightSettings); what is see-through has its alpha.
static func _item_arrays(item: GarmentItem, colors: Dictionary, mirrored: bool, finish: String = LightSettings.PLAIN) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var shades := PackedColorArray()
	var indices := PackedInt32Array()
	for q in HeldItemShape.polygons(item, colors):
		if LightSettings.finish_of(item, String(item.parts[int(q["part"])]["role"])) != finish:
			continue
		var color: Color = q["color"]
		if finish == LightSettings.GLASS:
			color.a = LightSettings.GLASS_ALPHA
		var flat: PackedFloat64Array = q["pts"]
		var n := flat.size() / 3
		var points := PackedVector3Array()
		for k in n:
			var p := Vec64.to_vector3(Vec64.at(flat, n - 1 - k if mirrored else k))
			points.push_back(Vector3(-p.x, p.y, p.z) if mirrored else p)
		var out := Vector3.ZERO
		for k in n:
			out += points[k].cross(points[(k + 1) % n])
		out = FigureAxes.direction_to_godot(out).normalized()
		var base := verts.size()
		for p in points:
			verts.push_back(FigureAxes.point_to_godot(p))
			normals.push_back(out)
			shades.push_back(color)
		for c in range(1, n - 1):
			indices.append_array(PackedInt32Array([base, base + c + 1, base + c]))
	if verts.is_empty():
		return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = shades
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


func _put_face(mesh: ArrayMesh) -> void:
	face_instance = _swap(face_instance, "Face", mesh if mesh.get_surface_count() > 0 else null, _material,
		mesh_instance.skin)
	if face_instance != null:                        # it lies on the head, whose shadow is the same
		face_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The figure for everything but its face: its parts, cloth, corners at rest and what it holds. Costs nothing after a
## blink, where `figure` makes the whole figure again.
func body_figure() -> LowpolyFigure:
	return _figure


## The figure in the pose it had, on a new skeleton or with something else in its hands or on its feet. (Where a clip
## plays, the clip then turns the bones again: RigAnimator, on `rebuilt`.)
func _pose_again() -> void:
	var by := driver
	driver = null
	apply_pose_values(_raw_pose)
	driver = by
	_read_at = []


## What the skeleton is made from: each bone's parent and rest, the figure's scale and its head's. The same for two
## figures, the skeleton of one serves the other. The hair's bones are left out: long hair lies on the clothes, so a
## cloak moves them, and what the game hung on the other bones must not go for that (_rehang).
func _skeleton_key() -> Array:
	if _figure == null:
		return []
	var out: Array = [_figure.scale, _figure.head_scale, swing]
	for part in _bones():
		if not part in LowpolyDrawn.TAIL_BONES and not part in LowpolyHair.HANG_BONES:
			out.append([part, _parent(part), _rest_local(part)])
	return out


## The hair's bones put where this figure's hair has them, on the skeleton there is, with a spring of its own. Nothing if
## they are there already.
func _rehang() -> void:
	var hair := [_figure.tail, _figure.hang]
	if hair == _hair:
		return
	_hair = hair
	if hair_spring != null:
		hair_spring.free()
	var bones := _bones()
	for bone in LowpolyDrawn.TAIL_BONES + LowpolyHair.HANG_BONES:
		skeleton.set_bone_rest(_bone[bone], _rest_local(bone))
		mesh_instance.skin.set_bind_pose(bones.find(bone), _rest_global(bone).affine_inverse())
	_still_hair()
	_add_spring()


## The hair's bones as they hang, with the head or the chest; the spring swings them.
func _still_hair() -> void:
	for bone in LowpolyDrawn.TAIL_BONES + LowpolyHair.HANG_BONES:
		var i: int = _bone[bone]
		skeleton.set_bone_pose_position(i, _hair_origin(bone))
		skeleton.set_bone_pose_rotation(i, Quaternion.IDENTITY)
		skeleton.set_bone_pose_scale(i, Vector3.ONE * _size(bone))


## The meshes made again on the skeleton there is (build, when the bones stand where they did): the body, and the
## cloth, picture and glass where the figure has them.
func _reskin() -> void:
	if _highlight != null:
		_highlight.free()
	_highlight = null
	highlighted = []
	highlight_polygons = 0
	_posed = PackedVector3Array()
	_laid = []
	_laid_stale = true
	_feet = LowpolyPose.feet(_figure)
	var skin := mesh_instance.skin
	mesh_instance.mesh = _make_mesh()
	var cloth: ArrayMesh = null
	if not _figure.cloths.is_empty():
		LowpolyCloth.bind_all(_figure)
		cloth = _make_cloth_mesh()
	cloth_instance = _swap(cloth_instance, "Cloth", cloth, _cloth_material, skin)
	var pictured := _make_mesh(PICTURED)
	var with_picture := pictured.get_surface_count() > 0 and not _figure.mask_picture.is_empty()
	picture_instance = _swap(picture_instance, "Picture", pictured if with_picture else null,
		_picture_material(_figure.mask_picture, world_light) if with_picture else null, skin)
	symbol_instance = _swap(symbol_instance, "Symbols", _symbol_mesh(), null, skin)
	var glass := _make_mesh(GLASS)
	glass_instance = _swap(glass_instance, "Glass", glass if glass.get_surface_count() > 0 else null,
		_glass_material(world_light), skin)
	_put_hands(_make_mesh(HANDS))
	_put_items(_figure.hung)
	_put_face(_make_mesh(FACE))


## A mesh node on the skeleton showing `mesh` (made if there is none), or none (freed) if `mesh` is null.
func _swap(node: MeshInstance3D, node_name: String, mesh: ArrayMesh, mat: Material, skin: Skin) -> MeshInstance3D:
	if mesh == null:
		if node != null:
			node.free()
		return null
	if node == null:
		node = MeshInstance3D.new()
		node.name = node_name
		node.layers = ItemLight.OWN if _on_holder else 1
		add_child(node)
		node.skin = skin
		node.skeleton = NodePath("../Skeleton")
	node.mesh = mesh
	node.material_override = mat
	return node


## The skeleton's bones: the seventeen parts, the cloth bones, then a ponytail's two and long hair's two (there without
## such hair too).
static func _bones() -> Array[String]:
	var out: Array[String] = []
	out.append_array(LowpolyLibrary.PARTS)
	out.append_array(LowpolyPose.CLOTH_BONES)
	out.append_array(LowpolyDrawn.TAIL_BONES)
	out.append_array(LowpolyHair.HANG_BONES)
	return out


## The spring that swings the hair, under the skeleton: a chain for a ponytail (from the tie to halfway down, then on
## to the tail's end) and one for shoulder-length or long hair (from the back of the head to halfway, then on to its
## bottom). Nothing with neither, or with swing off.
func _add_spring() -> void:
	hair_spring = null
	if not swing:
		return
	var chains: Array = []                         # [bones, points, stiffness, drag, gravity]
	if _figure.tail.size() >= 9:
		chains.append([LowpolyDrawn.TAIL_BONES, _figure.tail, TAIL_STIFFNESS, TAIL_DRAG, TAIL_GRAVITY])
	if _figure.hang.size() >= 9:
		chains.append([LowpolyHair.HANG_BONES, _figure.hang, HANG_STIFFNESS, HANG_DRAG, HANG_GRAVITY])
	if chains.is_empty():
		return
	hair_spring = SpringBoneSimulator3D.new()
	hair_spring.name = "HairSpring"
	skeleton.add_child(hair_spring)
	hair_spring.setting_count = chains.size()
	for i in chains.size():
		var bones: Array[String] = chains[i][0]
		var points: PackedFloat64Array = chains[i][1]
		hair_spring.set_root_bone_name(i, bones[0])
		hair_spring.set_end_bone_name(i, bones[1])
		hair_spring.set_extend_end_bone(i, true)
		hair_spring.set_end_bone_direction(i, SpringBoneSimulator3D.BONE_DIRECTION_FROM_PARENT)
		hair_spring.set_end_bone_length(i, FigureAxes.direction_to_godot(_point(points, 2) - _point(points, 1)).length())
		hair_spring.set_stiffness(i, float(chains[i][2]))
		hair_spring.set_drag(i, float(chains[i][3]))
		hair_spring.set_gravity(i, float(chains[i][4]))


## One of a hair chain's points (LowpolyFigure.tail, .hang): 0 where its first bone turns, 1 its second, 2 its end.
func _point(points: PackedFloat64Array, i: int) -> Vector3:
	return Vector3(points[3 * i], points[3 * i + 1], points[3 * i + 2])


func _clear() -> void:
	for child in get_children():
		if child is AnimationMixer:                  # what plays clips stays (RigAnimator): the new bones have the same names
			(child as AnimationMixer).clear_caches()
			continue
		remove_child(child)
		child.free()
	skeleton = null
	mesh_instance = null
	face_instance = null
	hands_instance = null
	hung_items = []                                  # freed with the skeleton they hung on
	cloth_instance = null
	glass_instance = null
	picture_instance = null
	symbol_instance = null
	_highlight = null
	highlighted = []
	highlight_polygons = 0
	_posed = PackedVector3Array()
	_laid = []
	_laid_stale = true
	_bone.clear()
	_key = []
	_hair = []


# ---------------------------------------------------------------------- posing ---

## Apply a named pose from Poses.
func apply_pose(pose_name: String) -> void:
	apply_pose_values(Poses.get_pose(pose_name))


## Apply explicit Euler angles in degrees: part name -> Vector3. The cloth bones turn with the legs. While the figure
## holds an item in both hands, its held pose replaces the pose's angles for both arms and hands (with_held).
func apply_pose_values(pose: Dictionary) -> void:
	_raw_pose = pose
	_pose = with_held(pose)
	_laid_stale = true
	_posed = PackedVector3Array()
	if not highlighted.is_empty():
		highlight([])                                # it was drawn where the figure stood
	if skeleton == null:
		return
	var t := LowpolyPose.transforms(_pose, _figure.parts, _figure.head_scale)
	_drop = LowpolyPose.drop(t, _pose, _feet)
	for part in LowpolyLibrary.PARTS:
		var i: int = _bone[part]
		skeleton.set_bone_pose_position(i, _rest_local(part).origin + _lowered(part, _drop) + _shift(part, _pose))
		skeleton.set_bone_pose_rotation(i, _turn(part, _pose).get_rotation_quaternion())
		skeleton.set_bone_pose_scale(i, Vector3.ONE * _size(part))
	var turns := LowpolyPose.cloth_turns(t)
	for bone in LowpolyPose.CLOTH_BONES:
		var i: int = _bone[bone]
		skeleton.set_bone_pose_position(i, _rest_local(bone).origin)
		skeleton.set_bone_pose_rotation(i, godot_basis(turns[bone]).get_rotation_quaternion())
	_still_hair()


## While a clip plays: the pose the bones have now (as posed: with what is held, and through a crossfade), read back when
## somebody asks for it. Nothing is read, and no script runs, otherwise.
func _read() -> void:
	if driver == null or skeleton == null or _figure == null:
		return
	driver._begin_if_waiting()
	var at := driver.place()
	if at == _read_at:
		return
	_read_at = at
	var sampled := driver.sampled()
	var pose := {}
	for part in LowpolyLibrary.PARTS:
		if not part.begins_with("clavicle_"):        # a clavicle goes with its arm
			pose[part] = MotionClips.angles(skeleton.get_bone_pose_rotation(_bone[part]))
	# how it stands is the clip's; part way through a crossfade it is neither clip's: then just where the hips are
	_drop = (rest_origin("pelvis").y - skeleton.get_bone_pose_position(_bone["pelvis"]).y) / FigureAxes.UNIT
	pose[LowpolyPose.GROUND] = sampled.get(LowpolyPose.GROUND, Vector3.ZERO)
	if absf(LowpolyPose.drop(LowpolyPose.transforms(pose, _figure.parts, _figure.head_scale), pose, _feet) - _drop) > 0.1:
		pose[LowpolyPose.GROUND] = Vector3(0.0, 0.0, -_drop)
	var raw := pose.duplicate()
	for part in _figure.held_pose.keys() + driver.over_parts + driver.grips:
		if not part.begins_with("clavicle_"):
			raw[part] = sampled.get(part, Vector3.ZERO)
	_pose = pose
	_raw_pose = raw
	_laid_stale = true
	_posed = PackedVector3Array()


## Godot calls this as it plays past a clip's moment (ClipBaker's call tracks); who plays the clip says who hears it.
func on_moment(what: String, clip: String) -> void:
	if driver != null:
		driver.on_moment(what, clip)


## And this at the start of a clip that does not loop: played backward, it has ended.
func on_start() -> void:
	if driver != null:
		driver.on_start()


## A clip plays from now (RigAnimator).
func drive(by: RigAnimator) -> void:
	driver = by
	_read_at = []


## A clip stopped or ended: the figure keeps the pose it has, as one it was given.
func settle() -> void:
	_read()
	driver = null
	_read_at = []


## What a clip worked out for this figure hangs on (ClipBaker): its skeleton, its soles and what it holds.
func clip_key() -> Array:
	return [_key, _feet, _figure.held_pose if _figure != null else {}]


## A part's joint from its parent's, at rest, in Godot space (the pelvis's: from the rig's origin).
func rest_origin(part: String) -> Vector3:
	return _rest_local(part).origin


## The corners of a foot at rest, in Godot space (LowpolyPose.feet).
func sole_corners(foot: String) -> PackedVector3Array:
	var flat: PackedFloat64Array = _feet.get(foot, PackedFloat64Array())
	var out := PackedVector3Array()
	for i in flat.size() / 3:
		out.push_back(FigureAxes.point_to_godot(Vec64.to_vector3(Vec64.at(flat, i))))
	return out


## A turn in the asset files' axes (x across, y depth, z up) as Godot's: M r M^T, M taking (x, y, z) to (-x, z, y).
static func godot_basis(r: PackedFloat64Array) -> Basis:
	var cols: Array[Vector3] = []
	for e in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)]:
		var f := Vec64.apply(r, Vec64.v(-e.x, e.z, e.y))
		cols.append(Vector3(-f[0], f[2], f[1]))
	return Basis(cols[0], cols[1], cols[2])


## The hanging cloth as one skinned surface, from its standing binding: each polygon with its own corners, so it keeps
## its own color and (flat shading, or a hard item's cloth) its own normal; smooth shading shares a normal wherever
## pieces of soft cloth meet.
func _make_cloth_mesh() -> ArrayMesh:
	return _mesh_of(_given["cloth"] if not _given.is_empty() else _cloth_arrays_of(_figure, flat_shading))


## The cloth no symbol is on, or, with `these`, only what these symbols are on, by number.
static func _cloth_arrays_of(of: LowpolyFigure, flat_shaded: bool, these: Array = []) -> Array:
	var numbers := _bone_numbers()
	var pieces: Array = []               # [corners (flat, standing), shares per corner, color]
	for c in of.cloths:
		var cloth: LowpolyCloth = c
		var points: PackedFloat64Array = cloth.bound["points"]
		var shares: Array = cloth.bound["shares"]
		for entry in cloth.bound["polys"]:
			var ids: PackedInt32Array = entry[0]
			var flat := PackedFloat64Array()
			var sh: Array = []
			for k in ids:
				flat.append_array(Vec64.at(points, k))
				sh.append(shares[k])
			var on := -1                                 # the symbol it has some of, and where in its picture it is
			var at := PackedVector2Array()
			for i in of.symbols.size():
				if on < 0 and of.symbols[i]["by"] == cloth.by and of.symbols[i]["place"] == ClothSymbols.BACK:
					var corners := PackedVector3Array()
					for k in ids:
						corners.append(Vec64.to_vector3(Vec64.at(points, k)))
					at = ClothSymbols.where(of.symbols[i], corners)
					on = i if not at.is_empty() else -1
			pieces.append([flat, sh, cloth.colors.get(String(entry[1]), Color.MAGENTA), cloth.hard, on, at])
	var sums := {}
	var own: Array = []
	for piece in pieces:
		var pts: PackedFloat64Array = piece[0]
		var n := PackedFloat64Array([0.0, 0.0, 0.0])
		for i in pts.size() / 3:
			n = Vec64.add(n, Vec64.cross(Vec64.at(pts, i), Vec64.at(pts, (i + 1) % (pts.size() / 3))))
		own.append(n)
		if bool(piece[3]):                                    # a hard item's: its own normals, and none of its neighbors'
			continue
		for i in pts.size() / 3:
			var key := Vector3i(roundi(pts[3 * i] * 1e4), roundi(pts[3 * i + 1] * 1e4), roundi(pts[3 * i + 2] * 1e4))
			sums[key] = Vec64.add(sums.get(key, PackedFloat64Array([0.0, 0.0, 0.0])), n)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var uvs := PackedVector2Array()
	for j in pieces.size():
		if (pieces[j][4] >= 0) if these.is_empty() else not these.has(pieces[j][4]):
			continue
		uvs.append_array(pieces[j][5])
		var pts: PackedFloat64Array = pieces[j][0]
		var base := verts.size()
		var count := pts.size() / 3
		for i in count:
			var key := Vector3i(roundi(pts[3 * i] * 1e4), roundi(pts[3 * i + 1] * 1e4), roundi(pts[3 * i + 2] * 1e4))
			var n: PackedFloat64Array = own[j] if flat_shaded or bool(pieces[j][3]) else sums[key]
			verts.push_back(FigureAxes.point_to_godot(Vec64.to_vector3(Vec64.at(pts, i))))
			normals.push_back(FigureAxes.direction_to_godot(Vec64.to_vector3(n)).normalized())
			colors.push_back(pieces[j][2])
			_push_weights(bones, weights, pieces[j][1][i], numbers)
		for i in range(1, count - 1):                       # Godot's front faces are clockwise: each fan triangle reversed
			indices.append_array(PackedInt32Array([base, base + i + 1, base + i]))
	if verts.is_empty():
		return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	if not these.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


func current_pose() -> Dictionary:
	return _pose.duplicate()


## The pose as it was given (apply_pose_values), without the held pose over it.
func raw_pose() -> Dictionary:
	return _raw_pose.duplicate()


## A pose with the figure's held pose over it (LowpolyFigure.held_pose): the arms that hold an item in both hands
## keep holding it, whatever the pose does with them.
func with_held(pose: Dictionary) -> Dictionary:
	var out := pose.duplicate()
	if _figure != null:
		for part in _figure.held_pose:
			out[part] = _figure.held_pose[part]
	return out


## How far the current pose lowers the figure to stand on the ground, in meters (0 for a pose that does not stand).
func ground_drop() -> float:
	return _drop * FigureAxes.UNIT


## What standing on the ground moves a part's bone by: the root (the pelvis) comes down, and everything under it with it.
func _lowered(part: String, drop_units: float) -> Vector3:
	return Vector3(0.0, -drop_units * FigureAxes.UNIT, 0.0) if _parent(part).is_empty() else Vector3.ZERO


## For every part: the transform that takes a point of the figure at rest to where that part carries it in the pose,
## in Godot space. The same transforms the skeleton applies, worked out here so that the figure's corners can be
## found without drawing it (picking, and the checks against lowpoly/expected.py).
func skinning(pose: Dictionary = _pose) -> Dictionary:
	pose = with_held(pose)
	var global := {}
	var out := {}
	var d := _drop if pose == _pose else LowpolyPose.drop(LowpolyPose.transforms(pose, _figure.parts, _figure.head_scale), pose, _feet)
	for part in LowpolyLibrary.PARTS:
		var local := Transform3D(_turn(part, pose).scaled(Vector3.ONE * _size(part)),
			_rest_local(part).origin + _lowered(part, d) + _shift(part, pose))
		var parent := _parent(part)
		global[part] = local if parent.is_empty() else (global[parent] as Transform3D) * local
		out[part] = (global[part] as Transform3D) * _rest_global(part).affine_inverse()
	for bone in LowpolyDrawn.TAIL_BONES:             # hair as it hangs, not as it swings
		out[bone] = out["head"]
	var s := _figure.head_scale                       # long hair at the head's size, about the head's pivot
	var hp := FigureAxes.pivot_to_godot(_pivot("head"))
	for bone in LowpolyHair.HANG_BONES:
		out[bone] = (out["chest"] as Transform3D) * Transform3D(Basis.from_scale(Vector3.ONE * s), hp * (1.0 - s))
	return out


## Every corner of the figure in a pose, in the asset files' units (x across, y depth, z up).
func posed_points(pose: Dictionary = _pose) -> PackedVector3Array:
	var out := PackedVector3Array()
	if figure == null:
		return out
	var m := skinning(pose)
	for k in figure.points.size():
		var rest := FigureAxes.point_to_godot(figure.points[k])
		var at := Vector3.ZERO
		var w: Dictionary = figure.weights[k]
		for part in w.keys():
			at += float(w[part]) * ((m[part] as Transform3D) * rest)
		out.push_back(FigureAxes.godot_to_point(at))
	return out


## The polygon a ray meets first, in its pose: its index in figure.polygons, or -1. The ray is in this rig's own
## space (Godot units and axes), as a camera gives it once taken into the rig's frame.
func pick(origin: Vector3, direction: Vector3) -> int:
	if figure == null:
		return -1
	var at := posed_godot()
	var best := INF
	var hit := -1
	for i in figure.polygons.size():
		var p: Dictionary = figure.polygons[i]
		if bool(p["hidden"]) or String(p["piece"]) in [LowpolyAssembler.FACE_PIECE, LowpolyGlasses.PIECE, LowpolyMask.PIECE,
				LowpolySkin.PIECE]:
			continue                         # the face, glasses and mask lie off the head, a skin mark off the body: a click on
			                                 # them picks what is under it
		var corners: PackedInt32Array = p["corners"]
		for j in range(1, corners.size() - 1):
			var t := _ray_triangle(origin, direction, at[corners[0]], at[corners[j]], at[corners[j + 1]])
			if t > 0.0 and t < best:
				best = t
				hit = i
	for piece in laid_cloth:                                 # hanging cloth in front of what was hit: nothing is picked
		var pts: PackedFloat64Array = piece[0]
		var c := PackedVector3Array()
		for k in pts.size() / 3:
			c.push_back(FigureAxes.point_to_godot(Vec64.to_vector3(Vec64.at(pts, k))))
		for j in range(1, c.size() - 1):
			var t := _ray_triangle(origin, direction, c[0], c[j], c[j + 1])
			if t > 0.0 and t < best:
				return -1
	return hit


## Every corner of the figure in its pose, in Godot space (kept until the figure or the pose changes).
func posed_godot() -> PackedVector3Array:
	_read()
	if _posed.is_empty() and figure != null:
		for v in posed_points():
			_posed.push_back(FigureAxes.point_to_godot(v))
	return _posed


## Light up these regions of the figure, in its pose: a see-through wash over their polygons and a line round them.
## An empty list puts the light out. For showing what a click would cover (the pointer over a region).
func highlight(regions: Array, color: Color = GameColors.UI_YELLOW) -> void:
	highlighted = regions.duplicate()
	highlight_polygons = 0
	if _highlight != null:
		_highlight.mesh = null
	if driver != null:                               # a figure on the move: it would be left where it was drawn
		highlighted = []
	if regions.is_empty() or figure == null or driver != null:
		return
	var at := posed_godot()
	var fill := PackedVector3Array()
	var edges := {}                      ## "a b" (low corner first) -> [times seen, from, to]
	for p in figure.polygons:
		if bool(p["hidden"]) or not regions.has(String(p["region"])) or String(p["piece"]) == LowpolyAssembler.FACE_PIECE:
			continue
		highlight_polygons += 1
		var corners: PackedInt32Array = p["corners"]
		var n := Vector3.ZERO
		for i in corners.size():
			n += at[corners[i]].cross(at[corners[(i + 1) % corners.size()]])
		var lift := n.normalized() * HIGHLIGHT_LIFT
		for i in range(1, corners.size() - 1):
			fill.append_array(PackedVector3Array([at[corners[0]] + lift, at[corners[i + 1]] + lift, at[corners[i]] + lift]))
		for i in corners.size():
			var a := corners[i]
			var b := corners[(i + 1) % corners.size()]
			var key := "%d %d" % [mini(a, b), maxi(a, b)]
			if edges.has(key):
				edges[key][0] += 1
			else:
				edges[key] = [1, at[a] + lift * 1.5, at[b] + lift * 1.5]
	var lines := PackedVector3Array()
	for e in edges.values():
		if int(e[0]) == 1:                               # an edge of the region, not one inside it
			lines.push_back(e[1])
			lines.push_back(e[2])
	if fill.is_empty():
		return
	if _highlight == null:
		_highlight = MeshInstance3D.new()
		_highlight.name = "Highlight"
		add_child(_highlight)
	var mesh := ArrayMesh.new()
	for surface in [[Mesh.PRIMITIVE_TRIANGLES, fill, Color(color.r, color.g, color.b, 0.38)],
			[Mesh.PRIMITIVE_LINES, lines, color]]:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surface[1]
		if (surface[1] as PackedVector3Array).is_empty():
			continue
		mesh.add_surface_from_arrays(surface[0], arrays)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = surface[2]
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.render_priority = 5
		if (surface[2] as Color).a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	_highlight.mesh = mesh


## How far along the ray it meets the triangle (either face), or -1 (Moller and Trumbore).
static func _ray_triangle(o: Vector3, d: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var e1 := b - a
	var e2 := c - a
	var h := d.cross(e2)
	var det := e1.dot(h)
	if absf(det) < 1e-12:
		return -1.0
	var inv := 1.0 / det
	var s := o - a
	var u := s.dot(h) * inv
	if u < 0.0 or u > 1.0:
		return -1.0
	var q := s.cross(e1)
	var v := d.dot(q) * inv
	if v < 0.0 or u + v > 1.0:
		return -1.0
	return e2.dot(q) * inv


## The bounds of the figure standing, in Godot space, for framing a camera. part: just that part's.
## The figure's bounds at rest (or a part's), as it is drawn: in Godot units and axes, at its scale, where the rig
## stands at the origin of what it is in (the editor's view, a GameCharacter).
func figure_aabb(part: String = "") -> AABB:
	if figure == null:
		return AABB()
	var b := figure.bounds(part)
	var a := FigureAxes.point_to_godot(b.position) * figure.scale
	var c := FigureAxes.point_to_godot(b.end) * figure.scale
	return AABB(a, c - a).abs()


# --------------------------------------------------------------------- helpers ---

func _parent(part: String) -> String:
	if part in LowpolyPose.CLOTH_BONES:
		return LowpolyPose.cloth_parent(part)
	if part in LowpolyDrawn.TAIL_BONES:
		return "head" if part == "tail_top" else "tail_top"
	if part in LowpolyHair.HANG_BONES:
		return "chest" if part == "hang_top" else "hang_top"
	return String((_figure.parts[part] as Dictionary)["parent"])


func _pivot(part: String) -> Vector3:
	if part in LowpolyPose.CLOTH_BONES:
		return Vec64.to_vector3(LowpolyPose.cloth_pivot(_figure.parts, part))
	if part in LowpolyDrawn.TAIL_BONES:              # with no ponytail, at the head's own pivot
		if _figure.tail.size() < 9:
			return (_figure.parts["head"] as Dictionary)["pivot"]
		return _point(_figure.tail, 0 if part == "tail_top" else 1)
	if part in LowpolyHair.HANG_BONES:               # with no long hair, at the chest's own pivot
		if _figure.hang.size() < 9:
			return (_figure.parts["chest"] as Dictionary)["pivot"]
		return _point(_figure.hang, 0 if part == "hang_top" else 1)
	return (_figure.parts[part] as Dictionary)["pivot"]


## A bone's rest, relative to its parent's: no turn, just the step from the parent's pivot to its own. A root's
## pivot is a point and takes the whole mapping; a child's is an offset and takes only its linear part
## (FigureAxes.direction_to_godot).
func _rest_local(part: String) -> Transform3D:
	var parent := _parent(part)
	if parent.is_empty():
		return Transform3D(Basis(), FigureAxes.pivot_to_godot(_pivot(part)))
	return Transform3D(Basis(), FigureAxes.direction_to_godot(_pivot(part) - _pivot(parent)))


## How big a bone draws what follows it, under its parent: the head and long hair's first bone at the figure's
## head_scale (0.9; the child's 0.81), all else 1. A ponytail's bones and long hair's second follow theirs.
func _size(bone: String) -> float:
	return _figure.head_scale if bone == "head" or bone == "hang_top" else 1.0


## Where a hair bone sits under its parent in every pose (with no turn of its own: the spring swings it). Long hair's
## first bone is under the chest but drawn at the head's size about the head's pivot: its step from the chest's
## pivot is the head's pivot's, plus its own from there at the head's size.
func _hair_origin(bone: String) -> Vector3:
	if bone != "hang_top" or _figure.head_scale == 1.0:
		return _rest_local(bone).origin
	var hp := FigureAxes.pivot_to_godot(_pivot("head"))
	return hp + (FigureAxes.pivot_to_godot(_pivot(bone)) - hp) * _figure.head_scale - FigureAxes.pivot_to_godot(_pivot("chest"))


func _rest_global(part: String) -> Transform3D:
	return Transform3D(Basis(), FigureAxes.pivot_to_godot(_pivot(part)))


## How a part is turned in a pose: Godot's Euler angles, in its usual order (as Node3D.rotation_degrees). A clavicle
## is not posed: it turns with its arm (the shoulder shrug, LowpolyPose.shrug_turn).
func _turn(part: String, pose: Dictionary) -> Basis:
	if part.begins_with("clavicle_"):
		var s := part.right(1)
		return godot_basis(LowpolyPose.shrug_turn(LowpolyPose.limb_turn("upper_arm_" + s, pose.get("upper_arm_" + s, Vector3.ZERO)), s))
	var v: Vector3 = pose.get(part, Vector3.ZERO)
	return Basis.from_euler(Vector3(deg_to_rad(v.x), deg_to_rad(v.y), deg_to_rad(v.z)))


## How far a part's joint is moved in a pose, in Godot space: an upper arm's rides on its clavicle
## (LowpolyPose.shrug_offset); nothing else moves.
func _shift(part: String, pose: Dictionary) -> Vector3:
	if not part.begins_with("upper_arm_"):
		return Vector3.ZERO
	var up := LowpolyPose.limb_turn(part, pose.get(part, Vector3.ZERO))
	return FigureAxes.direction_to_godot(Vec64.to_vector3(LowpolyPose.shrug_offset(up, part.right(1), _figure.parts)))


## One skinned surface. Each polygon has its own corners, so it keeps its own color and, for flat shading, its own
## normal on every corner: a polygon that is not quite flat is still one shade, as on the review sheets. For smooth
## shading a corner's normal is shared: the area-weighted sum of the normals of the visible polygons that use it.
## What a hard item made (hard: true) has its own normals in either: it is drawn flat on the smooth figure, and it
## is left out of its neighbors' sums, so its crisp shades do not spread onto them (lowpoly/picture.py likewise).
## `kind`: GLASS only the see-through polygons (a lens), their color's alpha how much of it shows; PICTURED only those
## a picture is drawn on (`uv`: where in it each corner is), when the figure has the picture; FACE only the face's; HANDS
## only what rides the hands, fists too; else all the others. What is held or carried is in none (_put_items).
## (With none of them, a mesh with no surface.)
const SOLID := 0
const GLASS := 1
const PICTURED := 2
const FACE := 3
const HANDS := 4
const SYMBOLS := 5                                 ## what a symbol on clothes is on (ClothSymbols), cloth that hangs too, or what is sewn (ClothDetails)
const NO_SYMBOL := Vector2(-1.0, -1.0)             ## in no symbol's picture
const HAND_PARTS: Array[String] = ["hand_L", "hand_R"]


## Which mesh a polygon is drawn in; -1 for a held or carried item's.
static func _kind_of(p: Dictionary, with_picture: bool) -> int:
	if p.has("see_through"):
		return GLASS
	if p.has("symbol") or p.has("detail"):
		return SYMBOLS
	if with_picture and p.has("uv"):
		return PICTURED
	var piece := String(p.get("piece", ""))
	if piece == HeldItemShape.PIECE or piece == HeldItemShape.CARRY_PIECE:
		return -1
	if String(p["part"]) in HAND_PARTS:
		return HANDS
	return FACE if _is_face(p) else SOLID


## Whether a polygon is in the face's mesh: the eyes, lids, brows and mouth, which share no corner with anything else.
## The age lines are the head's: an expression does not change them.
static func _is_face(p: Dictionary) -> bool:
	return String(p.get("piece", "")) == LowpolyAssembler.FACE_PIECE and String(p.get("role", "")) != LowpolyAge.ROLE


func _make_mesh(kind: int = SOLID) -> ArrayMesh:
	return _mesh_of(_given[kind] if not _given.is_empty() else _arrays_of(_figure, kind, flat_shading))


## Everything about a figure's meshes that takes time, worked out with no rig and no node, so that another thread can
## (FigureBuilder): {kind or "cloth": a surface's arrays, [] for none, "flat"}. Its cloth is bound too. For build().
static func meshes_of(of: LowpolyFigure, flat: bool) -> Dictionary:
	var out := {"flat": flat}
	for kind in [SOLID, GLASS, PICTURED, FACE, HANDS]:
		out[kind] = _arrays_of(of, kind, flat)
	for h in of.hung:
		_item_made(h)
	if not of.cloths.is_empty():
		LowpolyCloth.bind_all(of)
	out["cloth"] = _cloth_arrays_of(of, flat) if not of.cloths.is_empty() else []
	out[SYMBOLS] = _symbol_surfaces(of, flat)
	return out


## What symbols and sewn details are on, as surfaces: [a look, cull, arrays], one for each look (_look_of), and one more where a
## symbol is on hanging cloth, which shows its inside too.
static func _symbol_surfaces(of: LowpolyFigure, flat: bool) -> Array:
	if of.symbols.is_empty() and of.details.is_empty():
		return []
	var looks := {}                                  # a look's key -> [the look, its polygons' numbers]
	for i in of.polygons.size():
		var p: Dictionary = of.polygons[i]
		if (p.has("symbol") or p.has("detail")) and not bool(p["hidden"]):
			var look := _look_of(of, p.get("symbol", -1), p.get("detail", -1))
			var key := _look_key(look)
			if not looks.has(key):
				looks[key] = [look, []]
			looks[key][1].append(i)
	var out: Array = []
	for one: Array in looks.values():
		out.append([one[0], "cull_back", _arrays_of(of, SYMBOLS, flat, one[1])])
	if of.cloths.is_empty():
		return out
	var alike := {}                                  # [drawing, paint] -> the symbols' numbers
	for i in of.symbols.size():
		var key := [of.symbols[i]["drawing"], of.symbols[i]["paint"]]
		if not alike.has(key):
			alike[key] = []
		alike[key].append(i)
	for these: Array in alike.values():
		var hanging := _cloth_arrays_of(of, flat, these)
		if not hanging.is_empty():
			out.append([_look_of(of, these[0], -1), "cull_disabled", hanging])
	return out


static func _mesh_of(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if not arrays.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _bone_numbers() -> Dictionary:
	var out := {}
	for part in _bones():
		out[part] = out.size()                       # as build() adds them to the skeleton
	return out


## `these`: of SYMBOLS, the polygons, by number.
static func _arrays_of(of: LowpolyFigure, kind: int, flat_shaded: bool, these: Array = []) -> Array:
	var see_through := kind == GLASS
	var with_picture := not of.mask_picture.is_empty()
	var drawn: Array[int] = []                       # the polygons this mesh draws, found first: often none (glass)
	drawn.assign(these)
	for i in (of.polygons.size() if kind != SYMBOLS else 0):
		var p: Dictionary = of.polygons[i]
		if not bool(p["hidden"]) and _kind_of(p, with_picture) == kind:
			drawn.append(i)
	if drawn.is_empty():
		return []
	var shared := PackedByteArray()                  # the corners the hands use: only their polygons matter for them
	if kind == HANDS:
		shared.resize(of.points.size())
		for i in drawn:
			for k in of.polygons[i]["corners"]:
				shared[k] = 1
	var numbers := _bone_numbers()
	var newell := PackedVector3Array()              # each polygon's, worked out once for both uses
	newell.resize(of.polygons.size())
	var sums := PackedVector3Array()
	sums.resize(of.points.size())
	for i in (drawn if kind == FACE else range(of.polygons.size())):
		var p: Dictionary = of.polygons[i]
		# a hand hidden by its fist still counts: the wrist is shaded alike over both, so closing a hand changes no
		# other mesh
		if bool(p["hidden"]) and not p.has("closed"):
			continue
		var corners: PackedInt32Array = p["corners"]
		if kind == HANDS:
			var near := false
			for k in corners:
				near = near or shared[k] == 1
			if not near:
				continue
		var n := _newell(of, corners)
		newell[i] = n
		if p.has("see_through") or bool(p.get("hard", false)):
			continue
		for k in corners:
			sums[k] += n
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var sewn := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for i in drawn:
		var p: Dictionary = of.polygons[i]
		var corners: PackedInt32Array = p["corners"]
		var base := verts.size()
		var own := FigureAxes.direction_to_godot(newell[i]).normalized()
		var flat := flat_shaded or bool(p.get("hard", false))
		var color: Color = p["color"]
		color.a = float(p["see_through"]) if see_through else (0.0 if bool(p.get("unlit", false)) else 1.0)
		for k in corners:
			verts.push_back(FigureAxes.point_to_godot(of.points[k]))
			normals.push_back(own if flat else FigureAxes.direction_to_godot(sums[k]).normalized())
			colors.push_back(color)
			_push_weights(bones, weights, of.weights[k], numbers)
		if kind == PICTURED:
			uvs.append_array(p["uv"])
		elif kind == SYMBOLS:
			for c in corners.size():
				uvs.append(p["symbol_at"][c] if p.has("symbol") else NO_SYMBOL)
				sewn.append(p["detail_at"][c] if p.has("detail") else ClothDetails.NOWHERE)
		# A fan from the first corner, each triangle reversed: Godot's front faces are clockwise.
		for c in range(1, corners.size() - 1):
			indices.append_array(PackedInt32Array([base, base + c + 1, base + c]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	if kind == PICTURED or kind == SYMBOLS:
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	if kind == SYMBOLS:
		arrays[Mesh.ARRAY_TEX_UV2] = sewn
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## A polygon's normal, as long as twice its area (asset space): the sum of the cross products round it.
static func _newell(of: LowpolyFigure, corners: PackedInt32Array) -> Vector3:
	var n := Vector3.ZERO
	for i in corners.size():
		n += of.points[corners[i]].cross(of.points[corners[(i + 1) % corners.size()]])
	return n


## Four bones and four weights for a corner, the heaviest first; the body files give at most four.
static func _push_weights(bones: PackedInt32Array, weights: PackedFloat32Array, w: Dictionary, numbers: Dictionary) -> void:
	var b := PackedInt32Array([0, 0, 0, 0])
	var v := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var n := 0
	for part in w:                                   # sorted by insertion, heaviest first; ties keep the file's order
		var share := float(w[part])
		var at := n
		while at > 0 and v[at - 1] < share:
			at -= 1
		if at >= 4:
			continue
		for j in range(mini(n, 3), at, -1):
			b[j] = b[j - 1]
			v[j] = v[j - 1]
		b[at] = numbers[part]
		v[at] = share
		n = mini(n + 1, 4)
	bones.append_array(b)
	weights.append_array(v)


## How many pieces of hanging cloth the figure has.
func cloth_piece_count() -> int:
	var n := 0
	if _figure != null:
		for c in _figure.cloths:
			n += ((c as LowpolyCloth).bound.get("polys", []) as Array).size()
	return n


func polygon_count() -> int:
	return figure.visible_polygons() if figure != null else 0


func triangle_count() -> int:
	return figure.triangles() if figure != null else 0
