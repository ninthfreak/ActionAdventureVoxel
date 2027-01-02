@tool
class_name ClothDetails
extends RefCounted

## What is sewn on a garment: a closing down its front (a zip or buttons) and pockets (owner, 2027-01, for a workman's
## coveralls; SPEC.md section 7.7c). Each garment says which it has (GarmentItem.closing, pockets) and colors them by two
## color roles of its own, "closing" and "pocket", so a palette colors them as it does the cloth.
##
## They are paint, as symbols are (ClothSymbols): no shape of their own, no triangle more, and nothing bends differently.
## Here each polygon they can fall on is told where on the garment its corners are; the drawing is the shader's
## (LowpolyRig, DETAILS). One rule for every body: down in shares of its own chest, hips and thigh, whose bands are in the
## same places on all of them, so a button never lies on a fold; across in shares of its own shoulders, or of its thigh.
## It makes no shape, so it has no twin in lowpoly/.

const NONE := ""
const ZIP := "zip"
const BUTTONS := "buttons"
const CLOSINGS: Array[String] = [NONE, ZIP, BUTTONS]
const CLOSING_WORDS := {NONE: "None", ZIP: "Zip", BUTTONS: "Buttons"}
const CHEST := "chest"
const HIP := "hip"
const THIGH := "thigh"
const POCKETS: Array[String] = [CHEST, HIP, THIGH]
const POCKET_WORDS := {CHEST: "Chest", HIP: "Hip", THIGH: "Thigh"}
## The regions each is on: a garment that covers none of them has nowhere to put it.
const CLOSING_ON: Array[String] = ["upper_chest.L.F", "lower_chest.L.F", "belly.L.F", "waist.L.F", "hips.L.F"]
const ON := {CHEST: ["upper_chest.L.F", "lower_chest.L.F"], HIP: ["hips.L.F"], THIGH: ["upper_thigh.L", "lower_thigh.L"]}
const CLOSING_ROLE := "closing"
const POCKET_ROLE := "pocket"

## The body the drawing is measured on: its shoulders, half across, the heights of its parts, and its thigh's width.
const HALF := 5.0
const TALL := {"chest": 10.0, "pelvis": 5.25, "thigh_L": 5.0, "thigh_R": 5.0}
const THIGH_WIDE := 4.7
## Where the chest's pockets are in it, and how big a symbol is on one, of what it is on bare cloth: inside it, under its flap.
const CHEST_POCKET := Vector2(2.6, 4.2)
const ON_POCKET := 0.62
## Which drawing a corner is in, added to how far down it is: the chest's, the hips', a thigh's.
const HIPS_FROM := 100.0
const THIGH_FROM := 200.0
## A polygon with none of it.
const NOWHERE := Vector2(0.0, -100.0)
## A polygon that faces this little to the front (the cosine) has none of it.
const FACING := 0.05
## The way a thigh's pocket faces, turned out from the front: seen from in front and from the side.
const THIGH_TURN := 0.9


static func clean_closing(raw: Variant) -> String:
	return raw if raw is String and raw in CLOSINGS else NONE


static func clean_pockets(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	for pocket in POCKETS:
		if raw is Array and (raw as Array).has(pocket):
			out.append(pocket)
	return out


static func covers_closing(it: GarmentItem) -> bool:
	var covered := it.effective_coverage()
	return CLOSING_ON.any(func(region: String) -> bool: return covered.has(region))


static func covers(it: GarmentItem, pocket: String) -> bool:
	var covered := it.effective_coverage()
	return (ON[pocket] as Array).any(func(region: String) -> bool: return covered.has(region))


## The color pockets start in beside their cloth: the next darker of its hue, or the next lighter where there is none.
static func pocket_color(cloth: String) -> String:
	var cut := cloth.rfind(" ")
	var number := cloth.substr(cut + 1).to_int()
	for n in [number - 1, number + 1]:
		var near := "%s %d" % [cloth.left(cut), n]
		if cut > 0 and GameColors.has(near):
			return near
	return ClothSymbols.start_color(cloth)


## Put what is sewn on the worn garments on a dressed figure (before its shapes): each garment's in LowpolyFigure.details,
## and each polygon it can fall on told which, and where on the garment its corners are.
static func put(f: LowpolyFigure, body: LowpolyLibrary.Body, req: CharacterRequest) -> void:
	var boxes := {}
	for e: Dictionary in req.worn:
		var it := req.game_file.worn_item(e)
		if it == null or (it.closing == NONE and it.pockets.is_empty()) or (not req.solo_item.is_empty() and it.id != req.solo_item):
			continue
		if boxes.is_empty():
			for part in ["chest", "pelvis", "thigh_L", "thigh_R"]:
				boxes[part] = ClothSymbols._box(body, part)
		var palette := String(e.get("palette", ""))
		palette = palette if it.has_palette(palette) else it.first_palette()
		var flags := 0
		for pocket in it.pockets:
			flags |= 1 << POCKETS.find(pocket)
		var number := f.details.size()
		f.details.append({"by": it.id, "closing": CLOSINGS.find(it.closing), "pockets": flags,
			"closing_paint": CharacterRequest.role_tones(req, it.id, palette, CLOSING_ROLE)[1] if it.closing != NONE else Color.BLACK,
			"pocket_paint": CharacterRequest.role_tones(req, it.id, palette, POCKET_ROLE)[1] if flags != 0 else Color.BLACK})
		var half: float = (body.parts["upper_arm_L"]["pivot"] as Vector3).x - ClothSymbols.MIDDLE
		for p in f.polygons:
			if p["by"] != it.id or bool(p["hidden"]) or not boxes.has(p["part"]) or p.has("claimed"):
				continue
			var corners := PackedVector3Array()
			for k in p["corners"]:
				corners.append(f.points[k])
			var at := where(String(p["part"]), boxes[p["part"]], half, corners)
			if not at.is_empty():
				p["detail"] = number
				p["detail_at"] = at


## Where on the garment a polygon's corners are, in the drawing's measures; empty if it faces away from all of it.
static func where(part: String, box: AABB, half: float, corners: PackedVector3Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := Vector3.ZERO
	for i in corners.size():
		n += corners[i].cross(corners[(i + 1) % corners.size()])
	n = n.normalized()
	var share: float = TALL[part] / box.size.z
	if part == "chest" or part == "pelvis":
		if -n.y < FACING:
			return out
		for c in corners:
			out.append(Vector2((c.x - ClothSymbols.MIDDLE) * HALF / half, (box.end.z - c.z) * share + (HIPS_FROM if part == "pelvis" else 0.0)))
		return out
	var side := 1.0 if part == "thigh_L" else -1.0
	var ahead := Vector3(sin(THIGH_TURN) * side, -cos(THIGH_TURN), 0.0)
	if n.dot(ahead) < FACING:
		return out
	var across := Vector3(cos(THIGH_TURN) * side, sin(THIGH_TURN), 0.0)
	var middle := box.get_center()
	for c in corners:
		out.append(Vector2((c - middle).dot(across) * THIGH_WIDE / box.size.x, (box.end.z - c.z) * share + THIGH_FROM))
	return out


## A chest pocket's symbol goes on the pocket, where a garment has both: a symbol's frame (ClothSymbols.frame), moved and made smaller.
static func on_pocket(body: LowpolyLibrary.Body, frame: Dictionary) -> void:
	var chest := ClothSymbols._box(body, "chest")
	var half: float = (body.parts["upper_arm_L"]["pivot"] as Vector3).x - ClothSymbols.MIDDLE
	frame["size"] *= ON_POCKET
	frame["center"] = Vector3(ClothSymbols.MIDDLE + CHEST_POCKET.x * half / HALF, 0.0,
		chest.end.z - (CHEST_POCKET.y + 0.4) * chest.size.z / TALL["chest"])
