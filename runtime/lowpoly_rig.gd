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
## stays to choose. The light is the review sheets' even studio light, fixed to the camera, so
## the editor shows a figure as lowpoly/sheets.py draws it; it is a preview light, not the game's.

signal rebuilt

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, CULL_MODE;
PICTURE_UNIFORM
// Vertex colors are the game's colors as they are, lit as the review sheets light them, and shown as they are.
SRGB_TO_LINEAR

// The mesh's normals already say flat or smooth (LowpolyRig._make_mesh); they bend with the skin.
void fragment() {
	// hanging cloth is seen from both sides (the inside of a skirt, a cape from in front): its inside is lit as the
	// side it is
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	// lowpoly/picture.py: a key light from the upper left, a soft fill from the right, a little from above
	vec3 key = normalize(vec3(-0.45, 0.55, 0.7));
	vec3 fill = normalize(vec3(0.6, 0.1, 0.75));
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float light = 0.34 + 0.52 * clamp(dot(n, key), 0.0, 1.0) + 0.16 * clamp(dot(n, fill), 0.0, 1.0)
		+ 0.06 * clamp(dot(n, up), 0.0, 1.0);
	// A vertex color with no alpha marks a polygon drawn in its own color, untouched by the light: the eye's
	// white, iris, pupil and lash line, in their own colors. Nothing here writes ALPHA, so all of it is opaque.
	if (COLOR.a < 0.5) {
		light = 1.0;
	}
	ALBEDO = shown(clamp(PICTURE_COLOR * light, vec3(0.0), vec3(1.0)));
}
"""

## The same, for the polygons a picture is drawn on (a full-face mask's front under a painted texture, MaskPaint):
## the picture's pixel over the polygon's own color, lit as the rest. Each pixel is one flat color with hard edges
## close up (nearest); far off, where many pixels fall in one of the screen's, their mix (mipmaps), so a thin line
## neither flickers nor drops out as the figure moves. The picture's bare pixels are see-through black, so a mix of
## pixels is its color times how much of it is painted: the polygon's color shows through the rest.
const PICTURE_UNIFORM := "uniform sampler2D picture : filter_nearest_mipmap, repeat_disable;"
const PICTURE_COLOR := "(COLOR.rgb * (1.0 - texture(picture, UV).a) + texture(picture, UV).rgb)"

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
var skeleton: Skeleton3D = null
var mesh_instance: MeshInstance3D = null
## the hanging cloth (null when the figure has none): skinned like the body
var cloth_instance: MeshInstance3D = null
## see-through polygons (clear or tinted lenses; null when the figure has none): skinned like the body, drawn after it
var glass_instance: MeshInstance3D = null
## The eyes, lids, brows and mouth, as a mesh of their own: another face is another mesh here (show_face). Null with none.
var face_instance: MeshInstance3D = null
## the polygons a picture is drawn on (a painted full-face mask's front; null when the figure has none): skinned like
## the body, in a material of its own that holds the picture
var picture_instance: MeshInstance3D = null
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


## The game's colors are sRGB values, as a color picker and lowpoly/picture.py give them. The project renders with
## Forward+ (owner, 2026-12), which lights in linear light and turns the picture into sRGB at the end, so a color is
## turned into linear light before it is drawn; the Compatibility renderer draws in sRGB and takes it as it is
## (OUTPUT_IS_SRGB: Godot itself falls back to it where there is no Vulkan). Either way the screen shows the color
## given. (StandardMaterial3D does the same for its vertex colors with vertex_color_is_srgb, and for albedo_color.)
const SRGB_TO_LINEAR := """
vec3 shown(vec3 c) {
	if (OUTPUT_IS_SRGB) {
		return c;
	}
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}
"""


static func _glass_material() -> ShaderMaterial:
	if not _shared.has("glass"):
		var shader := Shader.new()
		shader.code = GLASS_SHADER.replace("SRGB_TO_LINEAR", SRGB_TO_LINEAR)
		var m := ShaderMaterial.new()
		m.shader = shader
		_shared["glass"] = m
	return _shared["glass"]


## One of each, shared by every rig: the shader has no settings of its own, so each figure shown need not compile
## its own copy.
static var _shared := {}


static func _make_material(cull: String) -> ShaderMaterial:
	if not _shared.has(cull):
		var shader := Shader.new()
		shader.code = SHADER_CODE.replace("CULL_MODE", cull).replace("SRGB_TO_LINEAR", SRGB_TO_LINEAR) \
			.replace("PICTURE_UNIFORM", "").replace("PICTURE_COLOR", "COLOR.rgb")
		var m := ShaderMaterial.new()
		m.shader = shader
		_shared[cull] = m
	return _shared[cull]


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
static func _picture_material(paint: Dictionary) -> ShaderMaterial:
	if not _shared.has("picture"):
		var shader := Shader.new()
		shader.code = SHADER_CODE.replace("CULL_MODE", "cull_back").replace("SRGB_TO_LINEAR", SRGB_TO_LINEAR) \
			.replace("PICTURE_UNIFORM", PICTURE_UNIFORM).replace("PICTURE_COLOR", PICTURE_COLOR)
		_shared["picture"] = shader
	var m := ShaderMaterial.new()
	m.shader = _shared["picture"]
	m.set_shader_parameter("picture", picture_texture(paint))
	return m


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
		if face_instance != null:
			face_instance.mesh = _make_mesh(FACE)


func material() -> ShaderMaterial:
	return _material


## Replace the whole figure, in this pose (part -> degrees), or in the pose it had. A figure whose bones stand where
## the last one's did (a new face, a blink, something else in a hand, other clothes on the same body) keeps the
## skeleton: what the game hung on a bone stays on it, the hair swings on, and only the meshes are made again.
## While a clip plays, `pose` is left aside: the clip goes on (RigAnimator).
func build(p_figure: LowpolyFigure, pose: Variant = null) -> void:
	if driver != null:
		_read()                                      # where the old figure is, before it is gone
	elif pose != null:
		_raw_pose = (pose as Dictionary).duplicate()
	var stood := [_figure.held_pose, _feet] if _figure != null else []
	figure = p_figure
	var key := _skeleton_key()
	if skeleton != null and _figure != null and key == _key:
		_reskin()
		if pose != null or stood != [_figure.held_pose, _feet]:
			_pose_again()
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
		picture_instance.material_override = _picture_material(_figure.mask_picture)
		add_child(picture_instance)
		picture_instance.skin = skin
		picture_instance.skeleton = NodePath("../Skeleton")
	var glass := _make_mesh(GLASS)
	if glass.get_surface_count() > 0:
		glass_instance = MeshInstance3D.new()
		glass_instance.name = "Glass"
		glass_instance.mesh = glass
		glass_instance.material_override = _glass_material()
		add_child(glass_instance)
		glass_instance.skin = skin
		glass_instance.skeleton = NodePath("../Skeleton")
	_put_face(_make_mesh(FACE))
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
	return _make_mesh(FACE, face)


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


## What the skeleton is made from: each bone's parent and rest, the figure's scale and its head's, and the hair's
## chains. The same for two figures, the skeleton of one serves the other.
func _skeleton_key() -> Array:
	if _figure == null:
		return []
	var out: Array = [_figure.scale, _figure.head_scale, swing, _figure.tail, _figure.hang]
	for part in _bones():
		out.append([part, _parent(part), _rest_local(part)])
	return out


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
		_picture_material(_figure.mask_picture) if with_picture else null, skin)
	var glass := _make_mesh(GLASS)
	glass_instance = _swap(glass_instance, "Glass", glass if glass.get_surface_count() > 0 else null,
		_glass_material(), skin)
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
		add_child(node)
		node.skin = skin
		node.skeleton = NodePath("../Skeleton")
	node.mesh = mesh
	node.material_override = mat
	return node


## The skeleton's bones: the seventeen parts, the cloth bones, then a ponytail's two and long hair's two (there without
## such hair too).
func _bones() -> Array[String]:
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
		if child is AnimationPlayer:                 # a clip's player stays (RigAnimator): the new bones have the same names
			(child as AnimationPlayer).clear_caches()
			continue
		remove_child(child)
		child.free()
	skeleton = null
	mesh_instance = null
	face_instance = null
	cloth_instance = null
	glass_instance = null
	picture_instance = null
	_highlight = null
	highlighted = []
	highlight_polygons = 0
	_posed = PackedVector3Array()
	_laid = []
	_laid_stale = true
	_bone.clear()
	_key = []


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
	for bone in LowpolyDrawn.TAIL_BONES + LowpolyHair.HANG_BONES:   # with the head or the chest; the spring swings them
		var i: int = _bone[bone]
		skeleton.set_bone_pose_position(i, _hair_origin(bone))
		skeleton.set_bone_pose_rotation(i, Quaternion.IDENTITY)
		skeleton.set_bone_pose_scale(i, Vector3.ONE * _size(bone))


## While a clip plays: the pose the bones have now (as posed: with what is held, and through a crossfade), read back when
## somebody asks for it. Nothing is read, and no script runs, otherwise.
func _read() -> void:
	if driver == null or skeleton == null or _figure == null:
		return
	driver._begin_if_waiting()
	var at := [driver.clip_name, driver.time]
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
	for part in _figure.held_pose:
		raw[part] = sampled.get(part, Vector3.ZERO)
	_pose = pose
	_raw_pose = raw
	_laid_stale = true
	_posed = PackedVector3Array()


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
	var pieces: Array = []               # [corners (flat, standing), shares per corner, color]
	for c in _figure.cloths:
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
			pieces.append([flat, sh, cloth.colors.get(String(entry[1]), Color.MAGENTA), cloth.hard])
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
	for j in pieces.size():
		var pts: PackedFloat64Array = pieces[j][0]
		var base := verts.size()
		var count := pts.size() / 3
		for i in count:
			var key := Vector3i(roundi(pts[3 * i] * 1e4), roundi(pts[3 * i + 1] * 1e4), roundi(pts[3 * i + 2] * 1e4))
			var n: PackedFloat64Array = own[j] if flat_shading or bool(pieces[j][3]) else sums[key]
			verts.push_back(FigureAxes.point_to_godot(Vec64.to_vector3(Vec64.at(pts, i))))
			normals.push_back(FigureAxes.direction_to_godot(Vec64.to_vector3(n)).normalized())
			colors.push_back(pieces[j][2])
			_push_weights(bones, weights, pieces[j][1][i])
		for i in range(1, count - 1):                       # Godot's front faces are clockwise: each fan triangle reversed
			indices.append_array(PackedInt32Array([base, base + i + 1, base + i]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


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
## a picture is drawn on (`uv`: where in it each corner is), when the figure has the picture; FACE only the face's; else
## all the others.
## (With none of them, a mesh with no surface.)
const SOLID := 0
const GLASS := 1
const PICTURED := 2
const FACE := 3


## Whether a polygon is in the face's mesh: the eyes, lids, brows and mouth, which share no corner with anything else.
## The age lines are the head's: an expression does not change them.
static func _is_face(p: Dictionary) -> bool:
	return String(p.get("piece", "")) == LowpolyAssembler.FACE_PIECE and String(p.get("role", "")) != LowpolyAge.ROLE


func _make_mesh(kind: int = SOLID, of: LowpolyFigure = null) -> ArrayMesh:
	if of == null:
		of = _figure
	var see_through := kind == GLASS
	var with_picture := not of.mask_picture.is_empty()
	var drawn: Array[int] = []                       # the polygons this mesh draws, found first: often none (glass)
	for i in of.polygons.size():
		var p: Dictionary = of.polygons[i]
		if not bool(p["hidden"]) and p.has("see_through") == see_through \
				and (with_picture and p.has("uv")) == (kind == PICTURED) and _is_face(p) == (kind == FACE):
			drawn.append(i)
	if drawn.is_empty():
		return ArrayMesh.new()
	var newell := PackedVector3Array()              # each polygon's, worked out once for both uses
	newell.resize(of.polygons.size())
	var sums := PackedVector3Array()
	sums.resize(of.points.size())
	for i in (drawn if kind == FACE else range(of.polygons.size())):
		var p: Dictionary = of.polygons[i]
		if bool(p["hidden"]):
			continue
		var corners: PackedInt32Array = p["corners"]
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
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for i in drawn:
		var p: Dictionary = of.polygons[i]
		var corners: PackedInt32Array = p["corners"]
		var base := verts.size()
		var own := FigureAxes.direction_to_godot(newell[i]).normalized()
		var flat := flat_shading or bool(p.get("hard", false))
		var color: Color = p["color"]
		color.a = float(p["see_through"]) if see_through else (0.0 if bool(p.get("unlit", false)) else 1.0)
		for k in corners:
			verts.push_back(FigureAxes.point_to_godot(of.points[k]))
			normals.push_back(own if flat else FigureAxes.direction_to_godot(sums[k]).normalized())
			colors.push_back(color)
			_push_weights(bones, weights, of.weights[k])
		if kind == PICTURED:
			uvs.append_array(p["uv"])
		# A fan from the first corner, each triangle reversed: Godot's front faces are clockwise.
		for c in range(1, corners.size() - 1):
			indices.append_array(PackedInt32Array([base, base + c + 1, base + c]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	if kind == PICTURED:
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A polygon's normal, as long as twice its area (asset space): the sum of the cross products round it.
func _newell(of: LowpolyFigure, corners: PackedInt32Array) -> Vector3:
	var n := Vector3.ZERO
	for i in corners.size():
		n += of.points[corners[i]].cross(of.points[corners[(i + 1) % corners.size()]])
	return n


## Four bones and four weights for a corner, the heaviest first; the body files give at most four.
func _push_weights(bones: PackedInt32Array, weights: PackedFloat32Array, w: Dictionary) -> void:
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
		b[at] = _bone[part]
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
