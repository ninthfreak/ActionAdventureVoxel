@tool
class_name ClothWear
extends RefCounted

## How a garment is worn: closed, or open to the chest, the belly or the waist, or unzipped, its two sides hanging apart (owner, 2027-01: "how it's worn like keeping it
## fully zipped up or partially open"; SPEC.md section 7.7d). It is the wearer's, as a symbol is: a worn entry's "open",
## left out for as the garment is made. Any garment with a zip or buttons (GarmentItem.closing) over the chest can be.
##
## Nothing new is cut: of the garment's special shapes, its open front (LowpolyFront) is given another depth, left out, or
## put in, and its collar is closed or spread with it. So it is a choice among shapes, with no twin in lowpoly/.

const AS_MADE := ""
const CLOSED := "closed"
const HEM := "to_hem"
const VISOR_UP := "visor_up"
const VISOR_DOWN := "visor_down"
## A garment's that opens, and a helmet's that has a visor (owner, 2027-01): one worn thing has the one kind or the other.
const OPEN: Array[String] = [CLOSED, "to_chest", "to_belly", "to_waist", HEM]
const VISOR: Array[String] = [VISOR_UP, VISOR_DOWN]
const WAYS: Array[String] = [CLOSED, "to_chest", "to_belly", "to_waist", HEM, VISOR_UP, VISOR_DOWN]
const WORDS := {AS_MADE: "As made", CLOSED: "Closed", "to_chest": "Open to the chest", "to_belly": "Open to the belly", "to_waist": "Open to the waist", HEM: "Unzipped",
	VISOR_UP: "Visor up", VISOR_DOWN: "Visor down"}
## What a policy sets (Catalog): each garment's on its own (owner, 2027-01: "Every piece of clothing should have its own options for
## how it's worn"), "open." and the garment's id: a jacket worn open says nothing of the shirt under it.
const ASPECT := "open."
## The region a garment must cover to have something to open.
const ON := "upper_chest.L.F"
## What one that is also trousers covers (coveralls): its front stops at the crotch, so it has no two sides to hang apart.
const LEGS := "upper_thigh.L"
const AS_MADE_CHOICE := "as_made"    ## a policy's word for as made, which opens or closes nothing an outfit came with: it undoes it


## In words, after the garment's name ("" for as made): "open to the belly".
static func describe(it: GarmentItem, chosen: Variant) -> String:
	var way := way_of(it, chosen)
	return String(WORDS[way]).to_lower() if way != AS_MADE else ""


static func clean(raw: Variant) -> String:
	return raw if raw is String and raw in WAYS else AS_MADE


## Whether there is anything to choose: a front that opens, or a visor.
static func can(it: GarmentItem) -> bool:
	return opens(it) or has_visor(it)


static func has_visor(it: GarmentItem) -> bool:
	return LowpolyHelmet.is_helmet(it) and LowpolyHelmet.clean(it.helmet)["visor"] != "none"


## A helmet with its visor as it is worn: itself where that is as made, or where it has none.
static func with_visor(it: GarmentItem, chosen: Variant) -> GarmentItem:
	var way := way_of(it, chosen)
	if not VISOR.has(way):
		return it
	var out := it.to_read()
	out.helmet = it.helmet.merged({"visor": "up" if way == VISOR_UP else "down"}, true)
	return out


static func opens(it: GarmentItem) -> bool:
	return it != null and it.closing != ClothDetails.NONE and it.effective_coverage().has(ON)


## Whether a garment can, in any of its versions.
static func ever(it: GarmentItem) -> bool:
	return it != null and it.version_names().any(func(name: String) -> bool: return can(it.in_version(name)))


## Whether a garment that can be opened can be worn this way: one with legs opens to the waist at most.
static func can_be(it: GarmentItem, way: String) -> bool:
	if VISOR.has(way):
		return has_visor(it)
	return opens(it) and not (way == HEM and it.effective_coverage().has(LEGS))


## The way this garment is worn, of the one chosen for it: as made where it cannot be opened or closed, and open to the waist
## where it cannot be unzipped all the way. (Who wears it keeps the choice: the garment may have a zip again.)
static func way_of(it: GarmentItem, chosen: Variant) -> String:
	var way := clean(chosen)
	if way == AS_MADE or can_be(it, way):
		return way
	return "to_waist" if way == HEM and opens(it) else AS_MADE


## The garment a policy's setting is about; "" if it is no such setting.
static func item_of(aspect: String) -> String:
	return aspect.trim_prefix(ASPECT) if aspect.begins_with(ASPECT) else ""


## The ways a garment can be worn in any of its versions, as a policy's words: as made first.
static func ways_of(it: GarmentItem) -> Array:
	var out: Array = [AS_MADE_CHOICE]
	if it != null:
		out.append_array(WAYS.filter(func(way: String) -> bool:
			return it.version_names().any(func(name: String) -> bool: return can_be(it.in_version(name), way))))
	return out


## Open or close one thing somebody wears.
static func give(c: CharacterDef, item_id: String, way: String) -> void:
	for e: Dictionary in c.worn:
		if e["item"] == item_id:
			e.erase("open")
			if not clean(way).is_empty():
				e["open"] = way


## The garment's special shapes worn that way, [{"type", "params"}]: its own (not copies: not to be changed) where it is as made.
static func specials_of(it: GarmentItem, chosen: Variant) -> Array:
	var way := way_of(it, chosen)
	if way == AS_MADE or VISOR.has(way):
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
	if colors.has("collar") or not colors.has("lapel") or not opens(it):
		return colors
	return colors.merged({"collar": colors["lapel"]})
