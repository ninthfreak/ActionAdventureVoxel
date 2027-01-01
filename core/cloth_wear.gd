@tool
class_name ClothWear
extends RefCounted

## How a garment is worn: closed, or open to the chest, the belly or the waist (owner, 2027-01: "how it's worn like keeping it
## fully zipped up or partially open"; SPEC.md section 7.7d). It is the wearer's, as a symbol is: a worn entry's "open",
## left out for as the garment is made. Any garment with a zip or buttons (GarmentItem.closing) over the chest can be.
##
## Nothing new is cut: of the garment's special shapes, its open front (LowpolyFront) is given another depth, left out, or
## put in, and its collar is closed or spread with it. So it is a choice among shapes, with no twin in lowpoly/.

const AS_MADE := ""
const CLOSED := "closed"
const WAYS: Array[String] = [CLOSED, "to_chest", "to_belly", "to_waist"]
const WORDS := {AS_MADE: "As made", CLOSED: "Closed", "to_chest": "Open to the chest", "to_belly": "Open to the belly", "to_waist": "Open to the waist"}
## What a policy sets (Catalog).
const ASPECT := "open"
## The region a garment must cover to have something to open.
const ON := "upper_chest.L.F"
const AS_MADE_CHOICE := "as_made"    ## a policy's word for as made, which opens or closes nothing an outfit came with: it undoes it


## In words, after the garment's name ("" for as made): "open to the belly".
static func describe(it: GarmentItem, chosen: Variant) -> String:
	var way := way_of(it, chosen)
	return String(WORDS[way]).to_lower() if way != AS_MADE else ""


static func clean(raw: Variant) -> String:
	return raw if raw is String and raw in WAYS else AS_MADE


static func can(it: GarmentItem) -> bool:
	return it != null and it.closing != ClothDetails.NONE and it.effective_coverage().has(ON)


## Whether a garment can be in any of its versions.
static func ever(it: GarmentItem) -> bool:
	return it != null and it.version_names().any(func(name: String) -> bool: return can(it.in_version(name)))


## The way this garment is worn, of the one chosen for it: as made where it cannot be opened or closed. (Who wears it keeps
## the choice: the garment may have a zip again.)
static func way_of(it: GarmentItem, chosen: Variant) -> String:
	return clean(chosen) if can(it) else AS_MADE


## What somebody wears that can be opened and closed, as worn entries.
static func worn_with(game: GameFile, c: CharacterDef) -> Array:
	return c.worn.filter(func(e: Dictionary) -> bool: return can(game.worn_item(e)))


## Open or close everything somebody wears that can be.
static func give(game: GameFile, c: CharacterDef, way: String) -> void:
	for e: Dictionary in worn_with(game, c):
		e.erase("open")
		if not clean(way).is_empty():
			e["open"] = way


## The garment's special shapes worn that way, [{"type", "params"}]: its own (not copies: not to be changed) where it is as made.
static func specials_of(it: GarmentItem, chosen: Variant) -> Array:
	var way := way_of(it, chosen)
	if way == AS_MADE:
		return it.specials
	var out: Array = []
	var front := {}
	var has_collar := false
	for s: Dictionary in it.specials:
		if s["type"] == "front":
			front = s
			continue
		if s["type"] == "collar":                            # a band stays one; points meet, or spread
			has_collar = true
			if (s["params"] as Dictionary).get("style", "points") != "band":
				s = {"type": "collar", "params": {"style": "points" if way == CLOSED else "open"}}
		out.append(s)
	if way != CLOSED:
		var params := {"lapels": 0, "cutaway": 0}
		params.merge(front.get("params", {}), true)
		params["depth"] = way
		out.append({"type": "front", "params": params})
	elif not has_collar and LowpolyFront.lapels_of(front.get("params", {"lapels": 0})) > 0:
		out.append({"type": "collar", "params": {"style": "band"}})        # the lapels stand up round the neck
	return out


## The colors by role it is drawn in: a collar made of its lapels is the lapels' color.
static func colors_of(it: GarmentItem, colors: Dictionary) -> Dictionary:
	if colors.has("collar") or not colors.has("lapel") or not can(it):
		return colors
	return colors.merged({"collar": colors["lapel"]})
