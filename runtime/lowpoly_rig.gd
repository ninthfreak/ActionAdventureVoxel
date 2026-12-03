@tool
class_name LowpolyRig
extends Node3D

## A low-poly character as Godot draws it: one skin that bends at its joints (SPEC.md section 0).
##
## A Skeleton3D has a bone for each of the thirteen parts, at the part's pivot, each under its parent. The figure is one
## skinned mesh: every corner follows the parts its weights name, in those shares (plain blended skinning, which is
## what the body files were made for). Posing turns the bones; nothing is rebuilt. A pose is the game's
## (runtime/poses.gd): part name -> Euler angles in degrees, in Godot space.
##
## The rig's origin is at the figure's feet on the ground. A pose that stands on the ground (its "ground" value,
## LowpolyPose.drop) lowers the whole skeleton until the lowest foot is there: a crouch lowers the hips instead of
## lifting the feet.
##
## Hanging cloth (skirts, capes: LowpolyCloth) is a second skinned mesh on the same skeleton: laid once standing, it
## follows the body and the cloth bones (LowpolyPose), which the skeleton has too and which every pose turns. Nothing
## is worked out per pose but those nine turns, so a pose costs the same with cloth as without.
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
	ALBEDO = shown(clamp(COLOR.rgb * light, vec3(0.0), vec3(1.0)));
}
"""

var figure: LowpolyFigure = null
var skeleton: Skeleton3D = null
var mesh_instance: MeshInstance3D = null
## the hanging cloth (null when the figure has none): skinned like the body
var cloth_instance: MeshInstance3D = null
## see-through polygons (clear or tinted lenses; null when the figure has none): skinned like the body, drawn after it
var glass_instance: MeshInstance3D = null
## that cloth in the current pose: [[polygon (flat points, asset units, posed), color], ...], worked out in full
## precision when asked (picking, checks), not for drawing
var laid_cloth: Array:
	get:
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

var _material: ShaderMaterial = null
## the same, drawn from both sides: for hanging cloth, whose inside shows (lowpoly/picture.py draws it so too)
var _cloth_material: ShaderMaterial = null
var _pose: Dictionary = {}
## how far the current pose lowers the figure, in the asset files' units (LowpolyPose.drop)
var _drop := 0.0
## the bare feet at rest (LowpolyPose.feet), for standing on the ground
var _feet: Dictionary = {}
var _bone: Dictionary = {}          ## part or cloth bone -> bone index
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
		shader.code = SHADER_CODE.replace("CULL_MODE", cull).replace("SRGB_TO_LINEAR", SRGB_TO_LINEAR)
		var m := ShaderMaterial.new()
		m.shader = shader
		_shared[cull] = m
	return _shared[cull]


## Flat or smooth: the normals change, so the mesh is made again (it is under a thousand triangles).
func set_flat_shading(on: bool) -> void:
	if on == flat_shading:
		return
	flat_shading = on
	if figure != null and mesh_instance != null:
		mesh_instance.mesh = _make_mesh()
		if cloth_instance != null:
			cloth_instance.mesh = _make_cloth_mesh()


func material() -> ShaderMaterial:
	return _material


## Replace the whole figure, in this pose (part -> degrees), or in the pose it had.
func build(p_figure: LowpolyFigure, pose: Variant = null) -> void:
	if pose != null:
		_pose = (pose as Dictionary).duplicate()
	figure = p_figure
	_clear()
	if figure == null:
		return
	_feet = LowpolyPose.feet(figure)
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
	if not figure.cloths.is_empty():
		LowpolyCloth.bind_all(figure)
		cloth_instance = MeshInstance3D.new()
		cloth_instance.name = "Cloth"
		cloth_instance.mesh = _make_cloth_mesh()
		cloth_instance.material_override = _cloth_material
		add_child(cloth_instance)
		cloth_instance.skin = skin
		cloth_instance.skeleton = NodePath("../Skeleton")
	var glass := _make_mesh(true)
	if glass.get_surface_count() > 0:
		glass_instance = MeshInstance3D.new()
		glass_instance.name = "Glass"
		glass_instance.mesh = glass
		glass_instance.material_override = _glass_material()
		add_child(glass_instance)
		glass_instance.skin = skin
		glass_instance.skeleton = NodePath("../Skeleton")
	apply_pose_values(_pose)
	rebuilt.emit()


## The skeleton's bones: the thirteen parts, then the cloth bones.
func _bones() -> Array[String]:
	var out: Array[String] = []
	out.append_array(LowpolyLibrary.PARTS)
	out.append_array(LowpolyPose.CLOTH_BONES)
	return out


func _clear() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	skeleton = null
	mesh_instance = null
	cloth_instance = null
	glass_instance = null
	_highlight = null
	highlighted = []
	highlight_polygons = 0
	_posed = PackedVector3Array()
	_laid = []
	_laid_stale = true
	_bone.clear()


# ---------------------------------------------------------------------- posing ---

## Apply a named pose from Poses.
func apply_pose(pose_name: String) -> void:
	apply_pose_values(Poses.get_pose(pose_name))


## Apply explicit Euler angles in degrees: part name -> Vector3. The cloth bones turn with the legs.
func apply_pose_values(pose: Dictionary) -> void:
	_pose = pose.duplicate()
	_laid_stale = true
	_posed = PackedVector3Array()
	if not highlighted.is_empty():
		highlight([])                                # it was drawn where the figure stood
	if skeleton == null:
		return
	var t := LowpolyPose.transforms(_pose, figure.parts)
	_drop = LowpolyPose.drop(t, _pose, _feet)
	for part in LowpolyLibrary.PARTS:
		var i: int = _bone[part]
		skeleton.set_bone_pose_position(i, _rest_local(part).origin + _lowered(part, _drop))
		skeleton.set_bone_pose_rotation(i, _turn(part, _pose).get_rotation_quaternion())
	var turns := LowpolyPose.cloth_turns(t)
	for bone in LowpolyPose.CLOTH_BONES:
		var i: int = _bone[bone]
		skeleton.set_bone_pose_position(i, _rest_local(bone).origin)
		skeleton.set_bone_pose_rotation(i, godot_basis(turns[bone]).get_rotation_quaternion())


## A turn in the asset files' axes (x across, y depth, z up) as Godot's: M r M^T, M taking (x, y, z) to (-x, z, y).
static func godot_basis(r: PackedFloat64Array) -> Basis:
	var cols: Array[Vector3] = []
	for e in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)]:
		var f := Vec64.apply(r, Vec64.v(-e.x, e.z, e.y))
		cols.append(Vector3(-f[0], f[2], f[1]))
	return Basis(cols[0], cols[1], cols[2])


## The hanging cloth as one skinned surface, from its standing binding: each polygon with its own corners, so it keeps
## its own color and (flat shading) its own normal; smooth shading shares a normal wherever pieces meet.
func _make_cloth_mesh() -> ArrayMesh:
	var pieces: Array = []               # [corners (flat, standing), shares per corner, color]
	for c in figure.cloths:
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
			pieces.append([flat, sh, cloth.colors.get(String(entry[1]), Color.MAGENTA)])
	var sums := {}
	var own: Array = []
	for piece in pieces:
		var pts: PackedFloat64Array = piece[0]
		var n := PackedFloat64Array([0.0, 0.0, 0.0])
		for i in pts.size() / 3:
			n = Vec64.add(n, Vec64.cross(Vec64.at(pts, i), Vec64.at(pts, (i + 1) % (pts.size() / 3))))
		own.append(n)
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
			var n: PackedFloat64Array = own[j] if flat_shading else sums[key]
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
	var global := {}
	var out := {}
	var d := _drop if pose == _pose else LowpolyPose.drop(LowpolyPose.transforms(pose, figure.parts), pose, _feet)
	for part in LowpolyLibrary.PARTS:
		var local := Transform3D(_turn(part, pose), _rest_local(part).origin + _lowered(part, d))
		var parent := _parent(part)
		global[part] = local if parent.is_empty() else (global[parent] as Transform3D) * local
		out[part] = (global[part] as Transform3D) * _rest_global(part).affine_inverse()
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
		if bool(p["hidden"]) or String(p["piece"]) in [LowpolyAssembler.FACE_PIECE, LowpolyGlasses.PIECE, LowpolyMask.PIECE]:
			continue                         # the face, glasses and mask lie off the head: a click on them picks the head under it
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
	if regions.is_empty() or figure == null:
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
func figure_aabb(part: String = "") -> AABB:
	if figure == null:
		return AABB()
	var b := figure.bounds(part)
	var a := FigureAxes.point_to_godot(b.position)
	var c := FigureAxes.point_to_godot(b.end)
	return AABB(a, c - a).abs()


# --------------------------------------------------------------------- helpers ---

func _parent(part: String) -> String:
	if part in LowpolyPose.CLOTH_BONES:
		return LowpolyPose.cloth_parent(part)
	return String((figure.parts[part] as Dictionary)["parent"])


func _pivot(part: String) -> Vector3:
	if part in LowpolyPose.CLOTH_BONES:
		return Vec64.to_vector3(LowpolyPose.cloth_pivot(figure.parts, part))
	return (figure.parts[part] as Dictionary)["pivot"]


## A bone's rest, relative to its parent's: no turn, just the step from the parent's pivot to its own. A root's
## pivot is a point and takes the whole mapping; a child's is an offset and takes only its linear part
## (FigureAxes.direction_to_godot).
func _rest_local(part: String) -> Transform3D:
	var parent := _parent(part)
	if parent.is_empty():
		return Transform3D(Basis(), FigureAxes.pivot_to_godot(_pivot(part)))
	return Transform3D(Basis(), FigureAxes.direction_to_godot(_pivot(part) - _pivot(parent)))


func _rest_global(part: String) -> Transform3D:
	return Transform3D(Basis(), FigureAxes.pivot_to_godot(_pivot(part)))


## How a part is turned in a pose: Godot's Euler angles, in its usual order (as Node3D.rotation_degrees).
func _turn(part: String, pose: Dictionary) -> Basis:
	var v: Vector3 = pose.get(part, Vector3.ZERO)
	return Basis.from_euler(Vector3(deg_to_rad(v.x), deg_to_rad(v.y), deg_to_rad(v.z)))


## One skinned surface. Each polygon has its own corners, so it keeps its own color and, for flat shading, its own
## normal on every corner: a polygon that is not quite flat is still one shade, as on the review sheets. For smooth
## shading a corner's normal is shared: the area-weighted sum of the normals of the visible polygons that use it.
## `see_through`: only the see-through polygons (a lens), their color's alpha how much of it shows; else all the others.
## (With none of them, a mesh with no surface.)
func _make_mesh(see_through: bool = false) -> ArrayMesh:
	var sums := PackedVector3Array()
	sums.resize(figure.points.size())
	for p in figure.polygons:
		if bool(p["hidden"]) or p.has("see_through"):
			continue
		var corners: PackedInt32Array = p["corners"]
		var n := _newell(corners)
		for k in corners:
			sums[k] += n
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for p in figure.polygons:
		if bool(p["hidden"]) or p.has("see_through") != see_through:
			continue
		var corners: PackedInt32Array = p["corners"]
		var base := verts.size()
		var own := FigureAxes.direction_to_godot(_newell(corners)).normalized()
		var color: Color = p["color"]
		color.a = float(p["see_through"]) if see_through else (0.0 if bool(p.get("unlit", false)) else 1.0)
		for k in corners:
			verts.push_back(FigureAxes.point_to_godot(figure.points[k]))
			normals.push_back(own if flat_shading else FigureAxes.direction_to_godot(sums[k]).normalized())
			colors.push_back(color)
			_push_weights(bones, weights, figure.weights[k])
		# A fan from the first corner, each triangle reversed: Godot's front faces are clockwise.
		for i in range(1, corners.size() - 1):
			indices.append_array(PackedInt32Array([base, base + i + 1, base + i]))
	if verts.is_empty():
		return ArrayMesh.new()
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


## A polygon's normal, as long as twice its area (asset space): the sum of the cross products round it.
func _newell(corners: PackedInt32Array) -> Vector3:
	var n := Vector3.ZERO
	for i in corners.size():
		n += figure.points[corners[i]].cross(figure.points[corners[(i + 1) % corners.size()]])
	return n


## Four bones and four weights for a corner, the heaviest first; the body files give at most four.
func _push_weights(bones: PackedInt32Array, weights: PackedFloat32Array, w: Dictionary) -> void:
	var entries: Array = []
	for part in w.keys():
		entries.append([float(w[part]), String(part)])
	entries.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in 4:
		if i < entries.size():
			bones.push_back(_bone[entries[i][1]])
			weights.push_back(entries[i][0])
		else:
			bones.push_back(0)
			weights.push_back(0.0)


## How many pieces of hanging cloth the figure has.
func cloth_piece_count() -> int:
	var n := 0
	if figure != null:
		for c in figure.cloths:
			n += ((c as LowpolyCloth).bound.get("polys", []) as Array).size()
	return n


func polygon_count() -> int:
	return figure.visible_polygons() if figure != null else 0


func triangle_count() -> int:
	return figure.triangles() if figure != null else 0
