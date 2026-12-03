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
## their own section of the wardrobe file and fill a SLOT: a character has one,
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
	"top": 30,
	"feet": 20,
	"bottom": 10,
}

## Listed top-down, matching draw order, so the editor's category menu reads
## the same way the figure stacks.
const CATEGORIES: Array[String] = [
	"hat", "back", "accessory", "belt", "other", "hands", "top", "feet", "bottom",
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
## dressed: kept in the wardrobe file under "held_items".
const HELD := "held"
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

## Special shapes: Array of {"type": String, "params": Dictionary}
var specials: Array = []

## A held item's parts (HeldItemShape.part): Array of Dictionary, drawn in order.
var parts: Array = []
## Where a held item's hand closes, and how the item turns in it: {"position": [x, y, z], "rotation": [x, y, z]}, in
## the item's own units (24 a meter) and degrees.
var grip: Dictionary = {"position": [0.0, 0.0, 0.0], "rotation": [0.0, 0.0, 0.0]}
## Where the other hand goes on a two-handed item ({} for a one-handed one): {"position": [x, y, z]}.
var second_grip: Dictionary = {}
## Where a held item hangs from when it is carried at a hip or on the back, and how it turns there:
## {"position": [x, y, z], "rotation": [x, y, z]}, or {} to hang from the grip's point, unturned
## (HeldItemShape.hang_of).
var hang: Dictionary = {}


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
		CLOTHES: return "Clothes"
	return p_slot.capitalize()


## Not clothing: a feature (a face accessory) or a held item.
func is_feature() -> bool:
	return slot != CLOTHES


func is_held() -> bool:
	return slot == HELD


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


## Give the item the roles a special shape colors (SpecialItem.roles_of), in every palette, where it lacks them.
func complete_roles_for(type: String) -> void:
	var wanted := SpecialItem.roles_of(type)
	for role in wanted.keys():
		if not roles.has(String(role)):
			roles.append(String(role))
		for palette in palettes.keys():
			var set_for: Dictionary = palettes[palette]
			if not set_for.has(role):
				set_for[String(role)] = String(wanted[role])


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
	if slot == HELD:
		var list: Array = []
		for part in parts:
			list.append(HeldItemShape.clean_part(part, roles[0] if not roles.is_empty() else DEFAULT_ROLE))
		out["parts"] = list
		out["grip"] = HeldItemShape.clean_grip(grip, true)
		if not second_grip.is_empty():
			out["second_grip"] = HeldItemShape.clean_grip(second_grip, false)
		if not hang.is_empty():
			out["hang"] = HeldItemShape.clean_grip(hang, false)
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

	if p_slot == HELD:
		item.parts.clear()
		var raw_parts: Variant = data.get("parts", [])
		if raw_parts is Array:
			for raw in raw_parts:
				if raw is Dictionary:
					item.parts.append(HeldItemShape.clean_part(raw, item.roles[0]))
		item.grip = HeldItemShape.clean_grip(data.get("grip", {}), true)
		item.second_grip = HeldItemShape.clean_grip(data.get("second_grip", {}), false)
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
