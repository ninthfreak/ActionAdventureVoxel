@tool
class_name GarmentItem
extends RefCounted

## One wearable item: clothing, or a feature such as a face accessory (SPEC.md 7.2).
##
## Every item has the full parametric definition -- the regions it covers, each
## with a color role and a bulk -- and, as well as that, any number of SPECIAL
## SHAPES: generated pieces anchored to the body at specific points whose shape
## is not otherwise derived from it (a skirt, a hood, a beard, a bun). A dress is
## therefore a bodice of regions plus a skirt shape; a hooded cloak is a hood and
## a cape. An item is never "parametric OR special" -- that was the first
## version's model, and it could not express a dress.
##
## The LEFT side is authored and the mirror flag says whether the right side
## mirrors it or has its own definition (sashes, one-shouldered tops). Turning
## mirror on does not delete right-side work; it is simply ignored while on.
##
## Features (a face accessory) are items like any other, but they live in
## their own section of the game file and fill a SLOT: a character has one,
## chosen, rather than any number of worn items. (Hair and facial hair were
## feature items once: they are the character's own values now, HairSettings
## and FacialHairSettings.)

## Clothing categories and their default draw order; higher draws on top
## (SPEC 7.2).
const CATEGORY_DRAW_ORDER := {
	"hat": 80,
	"back": 60,
	"accessory": 55,
	"belt": 50,
	"other": 45,
	"hands": 40,
	"full body": 35,                 ## one piece over both halves: coveralls, a unitard (owner, 2027-01); over a shirt and trousers, under gloves
	"top": 30,
	"feet": 20,
	"bottom": 10,
}

## Listed top-down, matching draw order, so the editor's category menu reads
## the same way the figure stacks.
const CATEGORIES: Array[String] = [
	"hat", "back", "accessory", "belt", "other", "hands", "full body", "top", "feet", "bottom",
]

## Feature slots and their draw order. A character's hair (which is no item: HairSettings.DRAW_ORDER, 70) sits under
## hats (80); its facial hair (LowpolyFacialHair.DRAW_ORDER, 65) under hair, so long bangs fall over it; a face
## accessory between them; all of them over clothes. The face itself is drawn last, on the head (LowpolyAssembler),
## under hair and hats in front of it.
const SLOT_DRAW_ORDER := {
	"face_accessory": 67,
}
## A face accessory (a long beard...) is optional and one at a time, so it is a slot. (Hair and facial hair were
## slots: they are the character's own values now.)
const FEATURE_SLOTS: Array[String] = ["face_accessory"]

const CLOTHES := ""

## The layers clothing is worn in, innermost first (owner, 2026-12): underclothes, clothes, outerwear, armor, and
## what goes over everything (belts, sashes, bandoliers). A layer says how far out an item sits, not what it is: where
## several worn items cover the same region, the highest layer shows; lower layers show wherever it does not cover.
## Underclothes are always skin-tight (their bulk counts as 0). Hair and facial hair are under all clothing.
const LAYERS: Array[String] = ["under", "clothes", "outer", "armor", "over"]
const LAYER_UNDER := "under"
const DEFAULT_LAYER := "clothes"
## Where a feature (hair, facial hair, a face accessory) stands among the layers: under them all.
const FEATURE_RANK := -1
## Held items (weapons, shields, tools, potions): built from parts, held in a hand (HeldItemShape). Not worn, not
## dressed: kept in the game file under "held_items".
const HELD := "held"
## A block's shape (BlockShape; SPEC.md section 7.9): parts in a 1 m cell, and nothing else: no colors (a block's
## color or texture is its material's, chosen where it is placed), no grip. Kept in the game file under "blocks". A
## block is a GarmentItem only so that the Items tab's panels, handles and undo work on it as they do on a held item.
const BLOCK := "block"
## A thing in the world that is neither a block nor held (ObjectShape; SPEC.md section 7.10): a vehicle, an appliance, a
## gun on a mount, a telephone. Parts, colors in roles and palettes as a held item has, and a size in blocks: the
## space it takes in the world. Kept in the game file under "objects".
const OBJECT := "object"
## The objects the Engines tab makes (made_on): engines, each made from a few values (GarmentItem.engine; EngineShape).
const ENGINE := "engine"
## Those made as vehicles: a frame, wheels and a body, from a few values and an outline (GarmentItem.vehicle; VehicleShape).
const VEHICLE := "vehicle"
const HELD_CATEGORIES: Array[String] = ["weapon", "shield", "tool", "consumable", "other"]
const DEFAULT_PALETTE := "default"
const DEFAULT_ROLE := "cloth"

## Edge style (SPEC 7.3 rule 7): soft for cloth, hard for plate. Kept in the file; the low-poly figure does not use
## it yet (lowpoly/README.md, "Not decided yet").
enum EdgeStyle { SOFT, HARD }
## The most bulk a region can take.
const MAX_BULK := 12

var id: String = ""
var name: String = ""
## "" for clothing, else the feature slot it fills.
var slot: String = CLOTHES
var category: String = "other"
var draw_order: int = 45
## Clothing only: which layer it is worn in (LAYERS). Where several worn items cover the same part of the body, the
## one in the highest layer shows.
var layer: String = DEFAULT_LAYER
var edge_style: int = EdgeStyle.SOFT
var mirror: bool = true

## Named parts of the design: cloth, trim, buckle...
var roles: Array[String] = [DEFAULT_ROLE]

## palette name -> {role name -> the name of one of the game's colors (GameColors), or a color reference}
var palettes: Dictionary = {}

## region key -> {"role": String, "bulk": int}
var coverage: Dictionary = {}

## Clothing of regions: where it has a place for a symbol (ClothSymbols.PLACES), colored by its role "symbol".
var symbol_places: Array[String] = []
## And what is sewn on it (ClothDetails): how its front closes (ClothDetails.CLOSINGS) and its pockets (POCKETS), colored by
## its roles "closing" and "pocket".
var closing: String = ClothDetails.NONE
var pockets: Array[String] = []
## The ways it is made (owner, 2027-01; SPEC.md 7.7d): its first, `version`, is its own closing and pockets, and each other is
## {name: {"closing", "pockets"}}; a helmet's is {name: {"helmet"}}, its own values (LowpolyHelmet.clean). With no others its one way needs no name. Who wears it says which: a worn entry's "version".
var version: String = DEFAULT_VERSION
var versions: Dictionary = {}
const DEFAULT_VERSION := "default"

## Special shapes: Array of {"type": String, "params": Dictionary}
var specials: Array = []

## A held item's parts (HeldItemShape.part): Array of Dictionary, drawn in order.
var parts: Array = []
## Where a held item's hand closes, and how the item turns in it: {"position": [x, y, z], "rotation": [x, y, z]}, in
## the item's own units (24 a meter) and degrees.
var grip: Dictionary = {"position": [0.0, 0.0, 0.0], "rotation": [0.0, 0.0, 0.0]}
## Where the other hand goes on a two-handed item ({} for a one-handed one): {"position": [x, y, z]}.
var second_grip: Dictionary = {}
## Clothing made of parts on the Items tab, as held items are (its `parts`), rather than of regions on the Clothes
## tab: a hat, worn on the head and fitted to it where its band sits (LowpolyHat). Its category is always "hat".
var made_of_parts := false
## A hat made of parts: how high on the head its band's bottom edge sits, in the head's own heights (42 is the top of
## every head; LowpolyHat.BAND_LOW to BAND_HIGH).
var band: float = LowpolyHat.BAND
## A hat made of parts that is a helmet: its shell's values (LowpolyHelmet.clean), {} for any other hat. It has no band:
## the shell is sized to the whole head.
var helmet: Dictionary = {}
## Which end of a held item goes back over the shoulder when it is carried there (HeldItemShape.over_shoulder): its top,
## as a rifle's barrel does, or its bottom, as a broom's bristles do, made standing on them. Made lying down, which end is
## its top: HeldItemShape.long_way.
const SHOULDER_TOP := "top"
const SHOULDER_BOTTOM := "bottom"
var shoulder_end: String = SHOULDER_TOP
## Where a held item hangs from when it is carried at a hip or on the back, and how it turns there:
## {"position": [x, y, z], "rotation": [x, y, z]}, or {} to hang from the grip's point, unturned
## (HeldItemShape.hang_of).
var hang: Dictionary = {}
## A held item, in one hand: held up in front, upright, the forearm raised (HeldItemShape.raised_up: a torch).
var raised := false
## A held item, in one hand: it can be aimed so (HeldItemShape.pointed: a pistol), and is carried with the elbow bent
## (HeldItemShape.at_ready). Held in both hands it can be anyway.
var aims := false
## A held item's points the game asks for by name (ItemPoints: where a shot leaves a gun, and its smoke): kind -> point.
var points: Dictionary = {}
## Where a held item can be placed in the world, as well as held (HeldItemShape.STAND, WALL, HANG; PlacedItem).
var placed: Array[String] = []
## The light a held item or an object gives (LightSettings); {} for none.
var light: Dictionary = {}
## How its color roles are finished, held items and objects: role -> LightSettings.GLOWS or GLASS (not there: plain).
var finishes: Dictionary = {}
## An object's size in blocks, [across, deep, tall] (ObjectShape.MAX_BLOCKS at most each way): the space it takes.
var blocks_size: Array = [1, 1, 1]
## The power an object takes to work, in kW, from a shaft or a belt: 0 for none. What an engine in it drives has its own (a mount's "needs_kw").
var needs_kw: float = 0.0
## An object's moving pieces (ObjectShape.clean_piece: name, on, pivot, motion, axis, low, high); a part says which it
## is in by its "piece" (none: the object's body, which does not move).
var pieces: Array = []
## An object's spots, where a person stands to use it or sits on it (ObjectShape.clean_spot: name, kind, on, place,
## facing).
var spots: Array = []
## An object's muzzles and exhausts, in the order they fire (ItemPoints.clean_outlet: kind, on, place, way); how far
## ahead, in meters, the muzzles of more than one barrel meet (0: they do not); and how fast the game aims it, in
## degrees a second (MountedGun).
var outlets: Array = []
var meets := 0.0
var turns_at := USUAL_TURNS_AT
const USUAL_TURNS_AT := 30.0
## An object's keyed clips (ObjectClips.clean_clip: name, length, loop, keys for its pieces).
var clips: Array = []
## An engine's values (EngineShape), from which an object that is one has all the rest made; {} for any other object.
var engine: Dictionary = {}
## The mounts for engines in an object that is none itself (a truck's): each {"size", "engine": the id of the one it comes with,
## "palette", "on", "place", "facing", "clip", "turns"} (EngineShape.clean_place). Linked: the engine is an item of the same game file.
var engines: Array = []
## A vehicle's values (VehicleShape), from which an object that is one has all the rest made but the engine in its mount; {} for any other.
var vehicle: Dictionary = {}
## What is bolted on a vehicle: each {"object": its id, "palette", "on", "at", "facing"} (BoltedThings.clean). Linked, as an engine is.
var bolted: Array = []
## Where on a vehicle something can stand (BoltedThings.surface): made with the rest of it, never written to a file.
var surfaces: Array = []


## The items this one has in it or on it by their ids, not copied: each [the Dictionary that says so, its key for the id].
func links() -> Array:
	return engines.map(func(e: Dictionary) -> Array: return [e, "engine"]) + bolted.map(func(b: Dictionary) -> Array: return [b, "object"])


static func create(p_id: String, p_name: String, p_category: String = "other") -> GarmentItem:
	var item := GarmentItem.new()
	item.id = p_id
	item.name = p_name
	item.category = p_category
	item.draw_order = default_draw_order(p_category)
	item.layer = default_layer(p_category)
	item.palettes = {DEFAULT_PALETTE: {DEFAULT_ROLE: GameColors.DEFAULT}}
	return item


## The colors a new held item starts in: light ones, to be seen against the editor's dark view (dark ones, the
## first choice, all but vanished there).
const HELD_START_COLORS := {"main": "cool gray 4", "detail": "brown 2"}


## A held item: one part to start from, in two roles.
static func create_held(p_id: String, p_name: String) -> GarmentItem:
	var item := create(p_id, p_name, "weapon")
	item.slot = HELD
	item.roles = ["main", "detail"]
	item.palettes = {DEFAULT_PALETTE: HELD_START_COLORS.duplicate()}
	item.parts = [HeldItemShape.new_part("box", "main")]
	return item


## A hat made of parts, worn on the head: a plain round crown to start from, the size of the opening a hat is made
## to (LowpolyHat), in two roles.
static func create_hat(p_id: String, p_name: String) -> GarmentItem:
	var item := create(p_id, p_name, "hat")
	item.made_of_parts = true
	item.roles = ["main", "detail"]
	item.palettes = {DEFAULT_PALETTE: HELD_START_COLORS.duplicate()}
	var crown := HeldItemShape.new_part("cylinder", "main")
	crown["size"] = [2.0 * LowpolyHat.RW, 2.0 * LowpolyHat.RD, 4.0]
	crown["position"] = [0.0, 0.0, 2.0]
	crown["sides"] = 12
	item.parts = [crown]
	return item


## Make a hat a helmet with these values, or change them; {} makes it a hat of parts alone again. The shell's roles
## (LowpolyHelmet.ROLES) come and go with it; a new hat's plain crown, which the shell takes the place of, goes too. `of`: the
## values of one of its versions ("": its first).
func set_helmet(values: Dictionary, of: String = "") -> void:
	if versions.has(of) and not values.is_empty():
		versions[of]["helmet"] = LowpolyHelmet.clean(values)
		return
	if values.is_empty():
		versions = {}
		version = DEFAULT_VERSION
	var was := not helmet.is_empty()
	helmet = {} if values.is_empty() else LowpolyHelmet.clean(values)
	var used := func(role: String) -> bool: return parts.any(func(p: Dictionary) -> bool: return String(p.get("role", "")) == role)
	if not helmet.is_empty() and not was:
		if parts.size() == 1 and JSON.stringify(parts) == JSON.stringify(create_hat("", "").parts):
			parts.clear()
		for role in LowpolyHelmet.ROLES:
			if not roles.has(role):
				roles.append(role)
			for palette in palettes:
				if not palettes[palette].has(role):
					palettes[palette][role] = LowpolyHelmet.START_COLORS[role]
		for role in roles.duplicate():
			if not LowpolyHelmet.ROLES.has(role) and not used.call(role):
				remove_role(role)
	elif helmet.is_empty() and was:
		if parts.is_empty():
			parts = create_hat("", "").parts
			parts[0]["role"] = roles[0]
		for role in LowpolyHelmet.ROLES:
			if roles.size() > 1 and not used.call(role):
				remove_role(role)


## A held item made into a hat worn on the head (true), or a hat made of parts into a held item of a category
## (false), its parts and colors kept: what the Items tab's category menu does. Its grip is kept while it is a hat,
## but not saved.
func set_worn_on_head(on: bool, held_category: String = "other") -> void:
	if on:
		slot = CLOTHES
		made_of_parts = true
		category = "hat"
		layer = default_layer(category)
	else:
		slot = HELD
		made_of_parts = false
		category = held_category if held_category in HELD_CATEGORIES else "other"
	draw_order = default_draw_order(category)


## A feature item for a slot: a face accessory.
static func create_feature(p_id: String, p_name: String, p_slot: String) -> GarmentItem:
	var item := create(p_id, p_name, p_slot)
	item.slot = p_slot
	item.draw_order = int(SLOT_DRAW_ORDER.get(p_slot, 70))
	return item


static func default_draw_order(p_category: String) -> int:
	if SLOT_DRAW_ORDER.has(p_category):
		return int(SLOT_DRAW_ORDER[p_category])
	return int(CATEGORY_DRAW_ORDER.get(p_category, 45))


static func layer_label(p_layer: String) -> String:
	match p_layer:
		"under": return "Underclothes"
		"clothes": return "Clothes"
		"outer": return "Outerwear"
		"armor": return "Armor"
		"over": return "Over everything"
	return p_layer.capitalize()


## The layer a new item of a kind starts in: belts and accessories go over everything, what is worn on the back is
## outerwear, the rest are clothes.
static func default_layer(p_category: String) -> String:
	match p_category:
		"belt", "accessory": return "over"
		"back": return "outer"
	return DEFAULT_LAYER


## Where it stands among everything worn: its layer's number (0 underclothes ... 4 over everything), or
## FEATURE_RANK for hair and the like.
func layer_rank() -> int:
	if slot != CLOTHES:
		return FEATURE_RANK
	return maxi(0, LAYERS.find(layer))


## One number to put worn things in order by: layer first, then the kind's own order within it (belt over top over
## bottom). Hanging cloth is laid in this order, each over the one before.
func stack_order() -> int:
	return layer_rank() * 1000 + draw_order


static func slot_label(p_slot: String) -> String:
	match p_slot:
		"face_accessory": return "Face accessory"
		HELD: return "Held items"
		BLOCK: return "Blocks"
		OBJECT: return "Objects"
		ENGINE: return "Engines"
		VEHICLE: return "Vehicles"
		CLOTHES: return "Clothes"
	return p_slot.capitalize()


## Not clothing: a feature (a face accessory) or a held item. (A block or an object is neither.)
func is_feature() -> bool:
	return slot != CLOTHES and slot != BLOCK and slot != OBJECT


func is_object() -> bool:
	return slot == OBJECT


func is_block() -> bool:
	return slot == BLOCK


func is_held() -> bool:
	return slot == HELD


## A hat made of parts, worn as clothing (made_of_parts).
func is_parts_hat() -> bool:
	return slot == CLOTHES and made_of_parts


## Which tab makes it, as the editor's item lists sort them: HELD for the Items tab (held items, and hats made of
## parts), CLOTHES for the Clothes tab (clothing of regions), ENGINE and VEHICLE for those made from values, else its slot.
func made_on() -> String:
	if is_engine():
		return ENGINE
	if is_vehicle():
		return VEHICLE
	return HELD if is_parts_hat() else slot


## An object made from an engine's values (EngineShape).
func is_engine() -> bool:
	return slot == OBJECT and not engine.is_empty()


## An object made from a vehicle's values (VehicleShape).
func is_vehicle() -> bool:
	return slot == OBJECT and not vehicle.is_empty()


## True when the item has any special shape.
func is_special() -> bool:
	return not specials.is_empty()


func has_coverage() -> bool:
	return not coverage.is_empty()


# ---------------------------------------------------------------- coverage --

## Set a region's role and bulk. Bulk 0 means recolor only.
func set_region(region_key: String, role: String, bulk: int) -> void:
	coverage[region_key] = {"role": role, "bulk": maxi(0, bulk)}


func clear_region(region_key: String) -> void:
	coverage.erase(region_key)


func covers(region_key: String) -> bool:
	return effective_coverage().has(region_key)


func role_for(region_key: String) -> String:
	var c := effective_coverage()
	if not c.has(region_key):
		return ""
	return String((c[region_key] as Dictionary)["role"])


## How far this item reaches in a region, which is what layering compares.
func bulk_for(region_key: String) -> int:
	var c := effective_coverage()
	if not c.has(region_key):
		return -1
	return int((c[region_key] as Dictionary)["bulk"])


## Coverage with the mirror flag applied: when mirror is on, the authored left
## side is reflected onto the right and any stored right-side entries are
## ignored (but kept on disk, so toggling the flag is not destructive).
func effective_coverage() -> Dictionary:
	if not mirror:
		return coverage
	var out := {}
	for key in coverage.keys():
		var k := String(key)
		if RegionMap.key_side(k) != RegionMap.SIDE_LEFT:
			continue
		out[k] = coverage[k]
		out[RegionMap.mirror_key(k)] = coverage[k]
	return out


func max_bulk() -> int:
	var best := 0
	var c := effective_coverage()
	for key in c.keys():
		best = maxi(best, int((c[key] as Dictionary)["bulk"]))
	return best


# ---------------------------------------------------------------- specials --

## Add a special shape with its default parameters (and the roles it colors, if the item lacks them). Returns its
## index.
func add_special(type: String) -> int:
	specials.append({"type": type, "params": SpecialItem.default_params(type)})
	complete_roles_for(type)
	return specials.size() - 1


## Give the item the roles a special shape colors (SpecialItem.roles_of), in every palette, where it lacks them. A role
## that starts as the item's own (SpecialItem.SAME_AS_ITEM: a lapel, a collar) takes the color the item's first role
## has in that palette.
func complete_roles_for(type: String) -> void:
	var wanted := SpecialItem.roles_of(type)
	var first := String(roles[0]) if not roles.is_empty() else ""
	for role in wanted.keys():
		if not roles.has(String(role)):
			roles.append(String(role))
		for palette in palettes.keys():
			var set_for: Dictionary = palettes[palette]
			if not set_for.has(role):
				var start := String(wanted[role])
				if start == SpecialItem.SAME_AS_ITEM:
					start = String(set_for.get(first, GameColors.DEFAULT)) if not first.is_empty() else GameColors.DEFAULT
				set_for[String(role)] = start


## Give it a place for a symbol, or take it away. With its first comes the color role they are painted in, and with its
## last that goes, unless something else is colored by it.
func set_symbol_place(place: String, on: bool) -> void:
	var now: Array = symbol_places.filter(func(p: String) -> bool: return p != place)
	if on:
		now.append(place)
	symbol_places = ClothSymbols.clean_places(now)
	_sync_painted_role(ClothSymbols.ROLE, not symbol_places.is_empty(), ClothSymbols.start_color)


## How its front closes (ClothDetails.CLOSINGS), in one of its versions ("": its first); the color role comes and goes with it.
func set_closing(to: String, of: String = "") -> void:
	if versions.has(of):
		versions[of]["closing"] = ClothDetails.clean_closing(to)
	else:
		closing = ClothDetails.clean_closing(to)
	_sync_sewn_roles()


## Give it a pocket, or take it away, in one of its versions, and with the first and the last their color role.
func set_pocket(pocket: String, on: bool, of: String = "") -> void:
	var now: Array = in_version(of).pockets.filter(func(p: String) -> bool: return p != pocket)
	if on:
		now.append(pocket)
	if versions.has(of):
		versions[of]["pockets"] = ClothDetails.clean_pockets(now)
	else:
		pockets = ClothDetails.clean_pockets(now)
	_sync_sewn_roles()


## The color roles of a zip or buttons and of pockets: there while any version has some.
func _sync_sewn_roles() -> void:
	var ways: Array = versions.values() + [{"closing": closing, "pockets": pockets}]
	_sync_painted_role(ClothDetails.CLOSING_ROLE, ways.any(func(v: Dictionary) -> bool: return v["closing"] != ClothDetails.NONE), ClothSymbols.start_color)
	_sync_painted_role(ClothDetails.POCKET_ROLE, ways.any(func(v: Dictionary) -> bool: return not v["pockets"].is_empty()), ClothDetails.pocket_color)


## Its versions, its first one first. One alone is no choice.
func version_names() -> Array[String]:
	var out: Array[String] = [version]
	out.append_array(versions.keys())
	return out


## The version somebody wears it in, as a worn entry says it: "" for its first, or for one it has not.
func version_worn(entry: Dictionary) -> String:
	return String(entry.get("version", "")) if versions.has(entry.get("version")) else ""


func has_version(name: String) -> bool:
	return name == version or versions.has(name)


## This garment in one of its versions: itself for its first, or a name it has not; else another item like it, to be read and
## never changed or kept (made each time: figures are built on other threads too).
func in_version(name: String) -> GarmentItem:
	if not versions.has(name):
		return self
	var out := to_read()
	if versions[name].has("helmet"):
		out.helmet = versions[name]["helmet"]
	else:
		out.closing = versions[name]["closing"]
		out.pockets = ClothDetails.clean_pockets(versions[name]["pockets"])
	return out


## Another item with all that this one has, the same lists and all: to be read, and never changed but for its plain values.
func to_read() -> GarmentItem:
	var out := GarmentItem.new()
	for p in get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out.set(p["name"], get(p["name"]))
	return out


## One more version, starting as `like`, but for its front: the next way of closing none has yet, which it is named after.
## Returns its name. A helmet's starts with a visor if none has one yet.
func add_version(like: String) -> String:
	var start := in_version(like)
	if not helmet.is_empty():
		return _add_helmet_version(start.helmet)
	if versions.is_empty() and version == DEFAULT_VERSION:
		version = _version_called(closing)
	var used: Array = versions.values().map(func(v: Dictionary) -> String: return v["closing"]) + [closing]
	var made := {"closing": start.closing, "pockets": start.pockets.duplicate()}
	if ClothDetails.covers_closing(self):
		for way in [ClothDetails.ZIP, ClothDetails.BUTTONS, ClothDetails.NONE]:
			if not used.has(way):
				made["closing"] = way
				break
	var name := _version_called(made["closing"]) if not used.has(made["closing"]) else "version"
	var n := 2
	var stem := name
	while has_version(name) or name == "version":
		name = "%s %d" % [stem, n]
		n += 1
	versions[name] = made
	_sync_sewn_roles()
	return name


func _add_helmet_version(like: Dictionary) -> String:
	var made := like.duplicate()
	var has_visor := version_names().any(func(one: String) -> bool: return in_version(one).helmet["visor"] != "none")
	if versions.is_empty() and version == DEFAULT_VERSION:
		version = "visor" if has_visor else "standard"
	var name := "version 2"
	if not has_visor and not has_version("visor"):
		made["visor"] = "down"
		name = "visor"
	var n := 2
	while has_version(name):
		n += 1
		name = "version %d" % n
	versions[name] = {"helmet": made}
	return name


static func _version_called(way: String) -> String:
	return String(ClothDetails.CLOSING_WORDS[way]).to_lower() if way != ClothDetails.NONE else "plain"


## Take a version away; its first, and the next is its first. The last stays.
func remove_version(name: String) -> void:
	if versions.is_empty() or not has_version(name):
		return
	if name == version:
		version = versions.keys()[0]
		if versions[version].has("helmet"):
			helmet = versions[version]["helmet"]
		else:
			closing = versions[version]["closing"]
			pockets = ClothDetails.clean_pockets(versions[version]["pockets"])
		name = version
	versions.erase(name)
	if versions.is_empty():
		version = DEFAULT_VERSION
	if helmet.is_empty():
		_sync_sewn_roles()


func _read_first_version(data: Dictionary) -> void:
	version = String(data["version"]) if data.get("version") is String and not String(data["version"]).is_empty() else DEFAULT_VERSION


## The color role something painted on it has (a symbol, a zip, pockets): there while it is, a color in every palette
## (`start`: from the cloth's), and gone with it unless something else is colored by it.
func _sync_painted_role(role: String, there: bool, start: Callable) -> void:
	if not there:
		if roles.has(role) and roles.size() > 1 and not coverage.values().any(func(e: Dictionary) -> bool: return e["role"] == role):
			remove_role(role)
		return
	if roles.has(role):
		return
	var cloth := roles[0]
	roles.append(role)
	for palette in palettes:
		if not palettes[palette].has(role):
			palettes[palette][role] = start.call(color_name_for(palette, cloth))


## The roles this item's special shapes read by name ({role: [type, ...]}): they cannot be renamed or removed while
## the shapes are on it.
func shape_roles() -> Dictionary:
	var out := {}
	for type in special_types():
		for role in SpecialItem.roles_of(type).keys():
			if not out.has(role):
				out[role] = []
			if not (out[role] as Array).has(type):
				(out[role] as Array).append(type)
	if not helmet.is_empty():
		for role in LowpolyHelmet.ROLES:
			out[role] = out.get(role, []) + ["helmet"]
	if not symbol_places.is_empty():
		out[ClothSymbols.ROLE] = out.get(ClothSymbols.ROLE, []) + [ClothSymbols.ROLE]
	var every: Array = version_names().map(in_version)
	for one: GarmentItem in every:
		if one.closing != ClothDetails.NONE and not out.get(ClothDetails.CLOSING_ROLE, []).has(one.closing):
			out[ClothDetails.CLOSING_ROLE] = out.get(ClothDetails.CLOSING_ROLE, []) + [one.closing]
	if every.any(func(one: GarmentItem) -> bool: return not one.pockets.is_empty()):
		out[ClothDetails.POCKET_ROLE] = out.get(ClothDetails.POCKET_ROLE, []) + ["pockets"]
	return out


func remove_special(index: int) -> void:
	if index >= 0 and index < specials.size():
		specials.remove_at(index)


func special_type(index: int) -> String:
	if index < 0 or index >= specials.size():
		return ""
	return String((specials[index] as Dictionary)["type"])


func special_params(index: int) -> Dictionary:
	if index < 0 or index >= specials.size():
		return {}
	return (specials[index] as Dictionary)["params"]


func set_special_param(index: int, key: String, value: Variant) -> void:
	if index < 0 or index >= specials.size():
		return
	((specials[index] as Dictionary)["params"] as Dictionary)[key] = value


func special_types() -> Array[String]:
	var out: Array[String] = []
	for entry in specials:
		out.append(String((entry as Dictionary)["type"]))
	return out


# -------------------------------------------------------------- palettes --

func palette_names() -> Array[String]:
	var out: Array[String] = []
	for k in palettes.keys():
		out.append(String(k))
	out.sort()
	return out


func has_palette(palette: String) -> bool:
	return palettes.has(palette)


func first_palette() -> String:
	if palettes.has(DEFAULT_PALETTE):
		return DEFAULT_PALETTE
	var names := palette_names()
	return names[0] if not names.is_empty() else ""


## The name of the color a role takes in a palette, or "" if unset.
func color_name_for(palette: String, role: String) -> String:
	var set_for: Dictionary = palettes.get(palette, {})
	return String(set_for.get(role, ""))


func set_color_name(palette: String, role: String, color_name: String) -> void:
	if not palettes.has(palette):
		palettes[palette] = {}
	(palettes[palette] as Dictionary)[role] = color_name


func add_role(role: String) -> void:
	if role in roles:
		return
	roles.append(role)
	# A new role needs a color in every palette, or it would render magenta.
	for palette in palettes.keys():
		var set_for: Dictionary = palettes[palette]
		if not set_for.has(role):
			set_for[role] = GameColors.DEFAULT


func remove_role(role: String) -> void:
	roles.erase(role)
	finishes.erase(role)
	var fallback := roles[0] if not roles.is_empty() else DEFAULT_ROLE
	for palette in palettes.keys():
		(palettes[palette] as Dictionary).erase(role)
	for key in coverage.keys():
		if String((coverage[key] as Dictionary)["role"]) == role:
			(coverage[key] as Dictionary)["role"] = fallback
	_rename_shape_role(role, fallback)
	for part in parts:
		if String((part as Dictionary).get("role", "")) == role:
			(part as Dictionary)["role"] = fallback


func rename_role(old_name: String, new_name: String) -> void:
	if old_name == new_name or new_name.is_empty() or new_name in roles:
		return
	var at := roles.find(old_name)
	if at < 0:
		return
	roles[at] = new_name
	if finishes.has(old_name):
		finishes[new_name] = finishes[old_name]
		finishes.erase(old_name)
	for palette in palettes.keys():
		var set_for: Dictionary = palettes[palette]
		if set_for.has(old_name):
			set_for[new_name] = set_for[old_name]
			set_for.erase(old_name)
	for key in coverage.keys():
		if String((coverage[key] as Dictionary)["role"]) == old_name:
			(coverage[key] as Dictionary)["role"] = new_name
	_rename_shape_role(old_name, new_name)
	for part in parts:
		if String((part as Dictionary).get("role", "")) == old_name:
			(part as Dictionary)["role"] = new_name


## Hand-drawn shapes paint with roles too, so a role change has to reach them.
func _rename_shape_role(old_name: String, new_name: String) -> void:
	for entry in specials:
		var params: Dictionary = (entry as Dictionary)["params"]
		if not params.has("cells"):
			continue
		for cell in (params["cells"] as Array):
			var c: Array = cell
			if c.size() >= 4 and String(c[3]) == old_name:
				c[3] = new_name


func add_palette(palette: String, copy_from: String = "") -> void:
	if palettes.has(palette):
		return
	var source: Dictionary = palettes.get(copy_from, {})
	var set_for := {}
	for role in roles:
		set_for[role] = String(source.get(role, GameColors.DEFAULT))
	palettes[palette] = set_for


# --------------------------------------------------------------- JSON I/O ---

func to_json() -> Dictionary:
	var out := {
		"name": name,
		"category": category,
		"draw_order": draw_order,
		"edge_style": edge_style_name(edge_style),
		"mirror": mirror,
		"roles": _to_plain_array(roles),
		"palettes": {},
	}
	if slot == CLOTHES:
		out["layer"] = layer
	for palette in palettes.keys():
		var set_for: Dictionary = palettes[palette]
		var copy := {}
		for role in set_for.keys():
			copy[String(role)] = String(set_for[role])
		out["palettes"][String(palette)] = copy

	var cov := {}
	for key in coverage.keys():
		var entry: Dictionary = coverage[key]
		cov[String(key)] = {"role": String(entry["role"]), "bulk": int(entry["bulk"])}
	out["coverage"] = cov
	if not symbol_places.is_empty():
		out["symbols"] = _to_plain_array(symbol_places)
	if closing != ClothDetails.NONE:
		out["closing"] = closing
	if not pockets.is_empty():
		out["pockets"] = _to_plain_array(pockets)
	if not versions.is_empty() and helmet.is_empty():
		out["version"] = version
		out["versions"] = {}
		for name in versions:
			out["versions"][name] = {"closing": versions[name]["closing"], "pockets": _to_plain_array(versions[name]["pockets"])}

	if not specials.is_empty():
		var list: Array = []
		for entry in specials:
			var e: Dictionary = entry
			list.append({
				"type": String(e["type"]),
				# Free-form, so normalized: an int must come back as an int or
				# the file stops round-tripping (it once did, as 1 -> 1.0).
				"params": JsonIO.normalize_numbers(e.get("params", {})),
			})
		out["specials"] = list
	if is_engine():                                      # the rest of it is made from these (EngineShape)
		out["engine"] = engine.duplicate()
	elif is_vehicle():                                   # and of a vehicle (VehicleShape), but for the engine in it
		out["vehicle"] = vehicle.duplicate(true)
		out["engines"] = engines.map(func(e: Dictionary) -> Dictionary: return {"engine": String(e["engine"]), "palette": String(e["palette"])})
		if not bolted.is_empty():
			out["bolted"] = bolted.map(BoltedThings.clean)
	elif slot == HELD or slot == OBJECT or slot == BLOCK or is_parts_hat():   # (the game file writes a block by BlockShape)
		var list: Array = []
		for part in parts:
			var clean := HeldItemShape.clean_part(part, roles[0] if not roles.is_empty() else DEFAULT_ROLE)
			if slot == OBJECT and not String((part as Dictionary).get("piece", "")).is_empty():
				clean["piece"] = String(part["piece"])
			list.append(clean)
		out["parts"] = list
	if slot == OBJECT and not is_engine() and not is_vehicle():
		out["size"] = ObjectShape.clean_size(blocks_size)
		if needs_kw > 0.0:
			out["needs_kw"] = ObjectShape.clean_kw(needs_kw)
		var list2: Array = []
		for piece in pieces:
			list2.append(ObjectShape.clean_piece(piece))
		out["pieces"] = list2
		var list3: Array = []
		for spot in spots:
			list3.append(ObjectShape.clean_spot(spot))
		out["spots"] = list3
		var list4: Array = []
		for clip in clips:
			list4.append(ObjectClips.clean_clip(clip))
		out["clips"] = list4
		if not outlets.is_empty():
			out["outlets"] = outlets.map(func(o: Dictionary) -> Dictionary: return ItemPoints.clean_outlet(o))
			out["meets"] = meets
			out["turns_at"] = turns_at
		if not engines.is_empty():
			out["engines"] = engines.map(func(e: Dictionary) -> Dictionary: return EngineShape.clean_place(e))
	if slot == HELD or slot == OBJECT:
		var finished := LightSettings.clean_finishes(finishes, roles)
		if not finished.is_empty():
			out["finishes"] = finished
		var lit := LightSettings.clean(light)
		if not lit.is_empty():
			out["light"] = lit
	if is_parts_hat():
		out["made_of_parts"] = true
		out["band"] = band
		if not helmet.is_empty():
			out["helmet"] = LowpolyHelmet.clean(helmet)
			if not versions.is_empty():
				out["version"] = version
				out["versions"] = {}
				for name in versions:
					out["versions"][name] = {"helmet": LowpolyHelmet.clean(versions[name]["helmet"])}
	if slot == HELD:
		out["grip"] = HeldItemShape.clean_grip(grip, true)
		if not second_grip.is_empty():
			out["second_grip"] = HeldItemShape.clean_grip(second_grip, false)
		if shoulder_end == SHOULDER_BOTTOM:
			out["shoulder_end"] = shoulder_end
		if not hang.is_empty():
			out["hang"] = HeldItemShape.clean_grip(hang, false)
		if raised:
			out["raised"] = true
		if aims:
			out["aims"] = true
		if not points.is_empty():
			out["points"] = ItemPoints.clean(points)
		if not placed.is_empty():
			out["placed"] = PlacedItem.clean_ways(placed)
	return out


static func edge_style_name(style: int) -> String:
	return "hard" if style == EdgeStyle.HARD else "soft"


static func edge_style_from_name(name: String) -> int:
	return EdgeStyle.HARD if name.to_lower() == "hard" else EdgeStyle.SOFT


static func from_json(p_id: String, data: Dictionary, p_slot: String = CLOTHES) -> GarmentItem:
	var item := GarmentItem.new()
	item.id = p_id
	item.slot = p_slot
	item.name = String(data.get("name", p_id))
	item.category = String(data.get("category", p_slot if p_slot != CLOTHES else "other"))
	item.draw_order = int(data.get("draw_order", default_draw_order(item.category)))
	# a file from before layers (version 4 and older): everything is plain clothes, as it was worn then
	item.layer = String(data.get("layer", DEFAULT_LAYER))
	if not (item.layer in LAYERS):
		item.layer = DEFAULT_LAYER
	item.edge_style = edge_style_from_name(String(data.get("edge_style", "soft")))
	item.mirror = bool(data.get("mirror", true))

	item.roles.clear()
	for role in (data.get("roles", [DEFAULT_ROLE]) as Array):
		item.roles.append(String(role))
	if item.roles.is_empty():
		item.roles.append(DEFAULT_ROLE)

	item.palettes.clear()
	var raw_palettes: Dictionary = data.get("palettes", {})
	for palette in raw_palettes.keys():
		var set_for: Dictionary = raw_palettes[palette]
		var copy := {}
		for role in set_for.keys():
			copy[String(role)] = String(set_for[role])
		item.palettes[String(palette)] = copy
	if item.palettes.is_empty():
		item.palettes[DEFAULT_PALETTE] = {item.roles[0]: GameColors.DEFAULT}

	var raw_cov: Dictionary = data.get("coverage", {})
	for key in raw_cov.keys():
		var entry: Dictionary = raw_cov[key]
		item.coverage[String(key)] = {
			"role": String(entry.get("role", DEFAULT_ROLE)),
			"bulk": maxi(0, int(entry.get("bulk", 0))),
		}

	for entry in (data.get("specials", []) as Array):
		var e: Dictionary = entry
		var params := JsonIO.normalize_numbers(e.get("params", {})) as Dictionary
		var type := String(e.get("type", ""))
		if type == "shape":
			# The voxel figure's drawn shape: under the chin it was the long beard, at the nape the ponytail's tail,
			# and becomes that type at its default settings. Any other is kept as it was, and not drawn.
			var became := String({"chin": "long_beard", "nape": "ponytail"}.get(String(params.get("anchor", "")), ""))
			if not became.is_empty():
				type = became
				params = SpecialItem.default_params(type)
		item.specials.append({"type": type, "params": params})

	for type in item.special_types():
		item.complete_roles_for(type)
	if p_slot == CLOTHES and not bool(data.get("made_of_parts", false)):                 # version 64
		item.symbol_places = ClothSymbols.clean_places(data.get("symbols"))
		if not item.symbol_places.is_empty():
			item._sync_painted_role(ClothSymbols.ROLE, true, ClothSymbols.start_color)
		item.closing = ClothDetails.clean_closing(data.get("closing"))              # version 66
		item.pockets = ClothDetails.clean_pockets(data.get("pockets"))
		if data.get("versions") is Dictionary and not data["versions"].is_empty():   # version 68
			item._read_first_version(data)
			for name in data["versions"]:
				if data["versions"][name] is Dictionary and not String(name).is_empty() and String(name) != item.version:
					item.versions[String(name)] = {"closing": ClothDetails.clean_closing(data["versions"][name].get("closing")),
						"pockets": ClothDetails.clean_pockets(data["versions"][name].get("pockets"))}
		var every: Array = item.version_names().map(item.in_version)
		if every.any(func(one: GarmentItem) -> bool: return one.closing != ClothDetails.NONE):
			item._sync_painted_role(ClothDetails.CLOSING_ROLE, true, ClothSymbols.start_color)
		if every.any(func(one: GarmentItem) -> bool: return not one.pockets.is_empty()):
			item._sync_painted_role(ClothDetails.POCKET_ROLE, true, ClothDetails.pocket_color)

	if p_slot == CLOTHES and data.get("made_of_parts", false) is bool and bool(data.get("made_of_parts", false)):
		item.made_of_parts = true                                                   # version 22
		item.category = "hat"
		var raw_band: Variant = data.get("band", LowpolyHat.BAND)
		item.band = clampf(float(raw_band) if (raw_band is float or raw_band is int) else LowpolyHat.BAND,
			LowpolyHat.BAND_LOW, LowpolyHat.BAND_HIGH)
		if data.get("helmet") is Dictionary:                                         # version 71
			item.helmet = LowpolyHelmet.clean(data["helmet"])
			if data.get("versions") is Dictionary and not data["versions"].is_empty():   # version 72
				item._read_first_version(data)
				for name in data["versions"]:
					if data["versions"][name] is Dictionary and not String(name).is_empty() and String(name) != item.version:
						item.versions[String(name)] = {"helmet": LowpolyHelmet.clean(data["versions"][name].get("helmet"))}
			for role in LowpolyHelmet.ROLES:
				if not item.roles.has(role):
					item.roles.append(role)
				for palette in item.palettes:
					if not item.palettes[palette].has(role):
						item.palettes[palette][role] = LowpolyHelmet.START_COLORS[role]
	if p_slot == OBJECT and data.get("engine") is Dictionary:                        # version 53
		item.engine = EngineShape.clean(data["engine"])
		item.finishes = LightSettings.clean_finishes(data.get("finishes"), item.roles)
		EngineShape.build(item)
		item.light = LightSettings.clean(data.get("light"))
		return item
	if p_slot == OBJECT and data.get("vehicle") is Dictionary:                       # version 57
		item.vehicle = VehicleShape.clean(data["vehicle"])
		var linked: Variant = data.get("engines")
		if linked is Array and not (linked as Array).is_empty() and linked[0] is Dictionary:
			item.engines = [EngineShape.clean_place(linked[0])]
		item.bolted = BoltedThings.clean_all(data.get("bolted"))                     # version 58
		VehicleShape.build(item)
		return item
	if p_slot == OBJECT:
		item.blocks_size = ObjectShape.clean_size(data.get("size", [1, 1, 1]))
		item.needs_kw = ObjectShape.clean_kw(data.get("needs_kw"))                     # version 73
	if p_slot == HELD or p_slot == OBJECT or p_slot == BLOCK or item.made_of_parts:
		item.parts.clear()
		var raw_parts: Variant = data.get("parts", [])
		if raw_parts is Array:
			for raw in raw_parts:
				if raw is Dictionary:
					item.parts.append(HeldItemShape.clean_part(raw, item.roles[0]))
					var piece: Variant = raw.get("piece", "")
					if p_slot == OBJECT and piece is String and not String(piece).is_empty():
						item.parts[-1]["piece"] = String(piece)
	if p_slot == HELD or p_slot == OBJECT:                                           # version 47
		item.finishes = LightSettings.clean_finishes(data.get("finishes"), item.roles)
		item.light = LightSettings.clean(data.get("light"))
	if p_slot == OBJECT:                                                             # version 35
		var raw_pieces: Variant = data.get("pieces", [])
		if raw_pieces is Array:
			for raw in raw_pieces:
				if raw is Dictionary:
					item.pieces.append(ObjectShape.clean_piece(raw))
		var raw_spots: Variant = data.get("spots", [])                            # version 36
		if raw_spots is Array:
			for raw in raw_spots:
				if raw is Dictionary:
					item.spots.append(ObjectShape.clean_spot(raw))
		var raw_clips: Variant = data.get("clips", [])                            # version 37
		if raw_clips is Array:
			for raw in raw_clips:
				if raw is Dictionary:
					item.clips.append(ObjectClips.clean_clip(raw))
		var raw_outlets: Variant = data.get("outlets", [])                        # version 50
		if raw_outlets is Array:
			for raw in raw_outlets:
				if raw is Dictionary:
					item.outlets.append(ItemPoints.clean_outlet(raw))
		var raw_engines: Variant = data.get("engines", [])                        # version 54
		if raw_engines is Array:
			for raw in raw_engines:
				if raw is Dictionary:
					item.engines.append(EngineShape.clean_place(raw))
		item.meets = clampf(ObjectShape._number(data.get("meets"), 0.0), 0.0, ItemPoints.MOST_MEETS)
		item.turns_at = clampf(ObjectShape._number(data.get("turns_at"), USUAL_TURNS_AT), 1.0, 360.0)
		ObjectShape.tidy(item)
	if p_slot == HELD:
		item.raised = data.get("raised") is bool and bool(data["raised"])            # version 47
		item.aims = data.get("aims") is bool and bool(data["aims"])                  # version 48
		item.points = ItemPoints.clean(data.get("points"))                             # version 49
		item.placed = PlacedItem.clean_ways(data.get("placed"))
		item.grip = HeldItemShape.clean_grip(data.get("grip", {}), true)
		item.second_grip = HeldItemShape.clean_grip(data.get("second_grip", {}), false)
		if data.get("shoulder_end") is String and String(data["shoulder_end"]) == SHOULDER_BOTTOM:                     # version 45
			item.shoulder_end = SHOULDER_BOTTOM
		item.hang = HeldItemShape.clean_grip(data.get("hang", {}), false)              # version 10

	# Version 1 files: an item was either parametric or special, never both.
	if String(data.get("kind", "")) == "special" and data.has("special_type"):
		item.specials.append({
			"type": String(data["special_type"]),
			"params": JsonIO.normalize_numbers(data.get("special_params", {})) as Dictionary,
		})
	return item


func duplicate_as(new_id: String, new_name: String) -> GarmentItem:
	var copy := GarmentItem.from_json(new_id, to_json(), slot)
	copy.name = new_name
	return copy


## Roles keep their authored order: it drives the editor's role list, so it is
## meaningful and must not be sorted.
static func _to_plain_array(list: Array[String]) -> Array:
	var out: Array = []
	for s in list:
		out.append(s)
	return out


## Short label for lists: "Tunic - top".
func display_label() -> String:
	return "%s - %s" % [name, category]
