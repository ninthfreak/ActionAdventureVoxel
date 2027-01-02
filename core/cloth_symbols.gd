@tool
class_name ClothSymbols
extends RefCounted

## Symbols on clothes (owner, 2026-12-31: "Things like big symbol on the back, or a small one on the pocket, or on one or
## both shoulders"; docs/SYMBOLS_AND_CATALOG.md). The signs' icons, by the same names (GameFile.sign_icons), always
## stenciled (owner, the same day), or the nearest drawing an icon has.
##
## The garment says which places it has (GarmentItem.symbol_places) and colors them all by its color role "symbol", so a
## palette colors a symbol as it does the cloth. Who wears it says which symbol is in each: a worn entry's
## {"item", "palette", "symbols": {place: icon}}. So one shirt serves every job.
##
## A symbol is paint: no shape of its own, and nothing bends differently. The garment's own polygons it falls on are drawn
## with its picture over their color (LowpolyRig, SYMBOLS). It makes no shape, so it has no twin in lowpoly/.

const BACK := "back"
const POCKET := "pocket"
const SHOULDER_L := "shoulder_L"
const SHOULDER_R := "shoulder_R"
const PLACES: Array[String] = [BACK, POCKET, SHOULDER_L, SHOULDER_R]
const WORDS := {BACK: "Back", POCKET: "Pocket", SHOULDER_L: "Left shoulder", SHOULDER_R: "Right shoulder"}
## The regions a place is on: a garment that covers none of them has nothing to put it on.
const ON := {BACK: ["upper_chest.L.B", "upper_chest.R.B", "lower_chest.L.B", "lower_chest.R.B"], POCKET: ["upper_chest.L.F"],
	SHOULDER_L: ["shoulder.L", "upper_arm.L"], SHOULDER_R: ["shoulder.R", "upper_arm.R"]}
const ROLE := "symbol"
## What a policy sets for a place: "symbol." and the place (Catalog), a symbol's name or none. (So no symbol is called that.)
const ASPECT := "symbol."
const NONE := "none"
## The color a garment's symbols start in: light on dark cloth, dark on light.
const LIGHT := "cool gray 4"
const DARK := "warm gray 1"
## A polygon that faces this little of the way a symbol does (the cosine) has none of it: a side seam, the top of a sleeve.
const FACING := 0.25
const GAP := 0.6                     ## between a hood and the symbol below it
const MIDDLE := 12.0                 ## x of the middle of every body, in the asset files' units


static func clean_places(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	for place in PLACES:
		if raw is Array and (raw as Array).has(place):
			out.append(place)
	return out


## {place: icon}: the places there are, each with a name an icon can have.
static func clean(raw: Variant) -> Dictionary:
	var out := {}
	for place in PLACES:
		if raw is Dictionary and (raw as Dictionary).get(place) is String and SignIcons.valid_id(raw[place]):
			out[place] = raw[place]
	return out


## Something worn, as it is kept everywhere: "symbols" only where there are some, "open" only where it is not as
## made (ClothWear), "version" only where it is said (GarmentItem.versions).
static func entry(item_id: String, palette: String, symbols: Variant = null, open: Variant = null, version: Variant = null) -> Dictionary:
	var out := {"item": item_id, "palette": palette}
	var some := clean(symbols)
	if not some.is_empty():
		out["symbols"] = some
	if not ClothWear.clean(open).is_empty():
		out["open"] = open
	if version is String and not version.is_empty():
		out["version"] = version
	return out


## What somebody wears that has this place, as worn entries.
static func worn_with(game: GameFile, c: CharacterDef, place: String) -> Array:
	return c.worn.filter(func(e: Dictionary) -> bool:
		var it := game.item(String(e["item"]))
		return it != null and it.symbol_places.has(place))


## Put a symbol, or NONE, in a place on all somebody wears that has it: a shirt and the jacket over it alike.
static func give(game: GameFile, c: CharacterDef, place: String, icon: String) -> void:
	for e: Dictionary in worn_with(game, c, place):
		var all := clean(e.get("symbols"))
		all.erase(place)
		if icon != NONE:
			all[place] = icon
		e.erase("symbols")
		e.merge(entry(e["item"], e["palette"], all, e.get("open"), e.get("version")), true)


## Of these symbols, those the garment has a place for. (Who wears it keeps the others: the garment may have it again.)
static func placed_on(it: GarmentItem, symbols: Variant) -> Dictionary:
	var out := clean(symbols)
	for place in out.keys():
		if not it.symbol_places.has(place):
			out.erase(place)
	return out


## Whether the garment covers a place, so that a symbol can be there: by its regions, or a cape over the back.
static func covers(it: GarmentItem, place: String) -> bool:
	var covered := it.effective_coverage()
	return (ON[place] as Array).any(func(region: String) -> bool: return covered.has(region)) \
		or (place == BACK and it.special_types().has("cape"))


## Which of the game file's drawings a symbol is drawn with (a key of GameFile.sign_drawings): stenciled, or the nearest
## the icon has. "" if there is no such icon.
static func drawing(game: GameFile, icon: String) -> String:
	var looks: Dictionary = game.sign_icons.get(icon, {})
	for look: String in [SignIcons.STENCIL] + SignIcons.NEAREST[SignIcons.STENCIL]:
		if looks.has(look) and game.sign_drawings.has(String(looks[look])):
			return String(looks[look])
	return ""


## What is on it in words: "arrow on the back, circle on the pocket" ("" for nothing).
static func describe(it: GarmentItem, symbols: Variant) -> String:
	var said := PackedStringArray()
	var some := placed_on(it, symbols)
	for place in some:
		said.append("%s on the %s" % [some[place], String(WORDS[place]).to_lower()])
	return ", ".join(said)


static func start_color(cloth: String) -> String:
	return DARK if GameColors.has(cloth) and GameColors.color(cloth).get_luminance() > 0.45 else LIGHT


## What drawing the worn symbols hangs on beside the request itself: an icon drawn anew is another picture.
static func key_of(req: CharacterRequest) -> Array:
	var out: Array = []
	for e: Dictionary in req.worn:
		for icon in clean(e.get("symbols")).values():
			out.append(drawing(req.game_file, icon))
	return out


## Put the symbols worn on a dressed figure (before its shapes: a lowered hood lies over the symbol, unpainted): each in
## LowpolyFigure.symbols, and each polygon it falls on told which, and where in the picture its corners are.
static func put(f: LowpolyFigure, body: LowpolyLibrary.Body, req: CharacterRequest) -> void:
	for e: Dictionary in req.worn:
		var it := req.game_file.worn_item(e)
		if it == null or (not req.solo_item.is_empty() and it.id != req.solo_item):
			continue
		var symbols := placed_on(it, e.get("symbols"))
		for place in symbols:
			var picture := drawing(req.game_file, symbols[place])
			if picture.is_empty():
				f.warnings.append("%s: there is no symbol '%s' (the Misc tab's Static sign page has them)" % [it.name, symbols[place]])
				continue
			var palette := String(e.get("palette", ""))
			var s := frame(body, place)
			if place == POCKET and it.pockets.has(ClothDetails.CHEST):
				ClothDetails.on_pocket(body, s)
			s.merge({"by": it.id, "place": place, "icon": symbols[place], "drawing": picture, "png": req.game_file.sign_drawings[picture],
				"paint": CharacterRequest.role_tones(req, it.id, palette if it.has_palette(palette) else it.first_palette(), ROLE)[1]})
			var number := f.symbols.size()
			f.symbols.append(s)
			for p in f.polygons:
				if p["by"] != it.id or p.has("symbol") or not String(p["part"]) in s["parts"]:
					continue
				var corners := PackedVector3Array()
				for k in p["corners"]:
					corners.append(f.points[k])
				var at := where(s, corners)
				if not at.is_empty():
					p["symbol"] = number
					p["symbol_at"] = at


## A back symbol on a cape with a hood of its own goes below the hood, which hangs down over the place it would have
## (`shaped`: the polygons from there on are the shapes').
static func below_hoods(f: LowpolyFigure, shaped: int) -> void:
	for s: Dictionary in f.symbols:
		if s["place"] != BACK or not f.cloths.any(func(c: LowpolyCloth) -> bool: return c.by == s["by"]):
			continue
		var low: float = s["center"].z + s["size"] * 0.5 + GAP
		for i in range(shaped, f.polygons.size()):
			var p: Dictionary = f.polygons[i]
			if p["by"] == s["by"] and not bool(p["hidden"]):
				for k in p["corners"]:
					if f.points[k].y > MIDDLE:
						low = minf(low, f.points[k].z)
		s["center"].z = low - GAP - s["size"] * 0.5


## Where a place is on a body: {"center", "size" (the picture's side), "out" (the way it faces), "along" (the picture's
## right), "parts"}, in the asset files' units and axes. One rule for every body: shares of its own shoulders and arm,
## measured from the top of the chest; the back's stays over the belt.
static func frame(body: LowpolyLibrary.Body, place: String) -> Dictionary:
	var chest := _box(body, "chest")
	var half: float = (body.parts["upper_arm_L"]["pivot"] as Vector3).x - MIDDLE
	match place:
		BACK:
			var size := minf(half * 1.3, 6.6)
			return {"center": Vector3(MIDDLE, 0.0, chest.end.z - 2.0 - size * 0.5), "size": size, "out": Vector3(0, 1, 0),
				"along": Vector3(-1, 0, 0), "parts": ["chest", "pelvis"]}
		POCKET:
			return {"center": Vector3(MIDDLE + half * 0.5, 0.0, chest.end.z - 3.4), "size": half * 0.46, "out": Vector3(0, -1, 0),
				"along": Vector3(1, 0, 0), "parts": ["chest"]}
	var side := 1.0 if place == SHOULDER_L else -1.0
	var part := "upper_arm_L" if place == SHOULDER_L else "upper_arm_R"
	var arm := _box(body, part)
	var wide := minf(arm.size.y * 0.85, 3.4)
	return {"center": Vector3(0.0, arm.get_center().y, arm.end.z - 1.7 - wide * 0.5), "size": wide, "out": Vector3(side, 0, 0),
		"along": Vector3(0, side, 0), "parts": [part]}


static func _box(body: LowpolyLibrary.Body, part: String) -> AABB:
	var out := AABB()
	var some := false
	for p in body.polygons:
		if p["part"] == part:
			for k in p["corners"]:
				out = out.expand(body.points[k]) if some else AABB(body.points[k], Vector3.ZERO)
				some = true
	return out


## Where in a symbol's picture a polygon's corners are (0 to 1 is the picture); empty if none of it falls there.
static func where(s: Dictionary, corners: PackedVector3Array) -> PackedVector2Array:
	var n := Vector3.ZERO
	for i in corners.size():
		n += corners[i].cross(corners[(i + 1) % corners.size()])
	if n.normalized().dot(s["out"]) < FACING:
		return PackedVector2Array()
	var out := PackedVector2Array()
	var box := Rect2()
	for i in corners.size():
		var d: Vector3 = corners[i] - s["center"]
		var at := Vector2(d.dot(s["along"]) / s["size"] + 0.5, 0.5 - d.z / s["size"])
		out.append(at)
		box = box.expand(at) if i > 0 else Rect2(at, Vector2.ZERO)
	return out if box.intersects(Rect2(0, 0, 1, 1)) else PackedVector2Array()
