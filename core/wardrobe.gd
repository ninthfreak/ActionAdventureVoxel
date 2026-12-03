@tool
class_name Wardrobe
extends RefCounted

## The one wardrobe file (SPEC.md section 7.1).
##
## Everything a character wears lives here: every clothing item, every feature
## (face accessories), every held item, every eye set, the saved outfits and the
## saved characters (whose hair and facial hair are their own values). Bodies and heads are separate library files.
## The colors are not here: they are the game's one fixed list (GameColors), and
## an item's palettes name colors of it.
##
## Clothing and features are both GarmentItems -- features "work like clothes"
## -- but they are kept in their own sections, because they are used
## differently: clothes are worn in any number, a feature fills a slot.
##
## SPEC section 12 requires that save -> load -> save be identical. That holds
## because JsonIO sorts every key, colors are stored as "#rrggbb" rather than
## floats, free-form numbers are normalized, and nothing here depends on
## dictionary insertion order.
##
## File versions:
##   1  a color list ("palette"), items, outfits. Hair was a clothing category.
##   2  adds "features" (by slot) and "eye_sets"; items may carry several
##      special shapes alongside their regions. Version 1 files load, and hair
##      items move to the hair slot.
##   3  adds "characters" (saved characters).
##   4  adds "held_items" (weapons, shields, tools, potions: built from parts, held in a hand), and a saved character's
##      held items. Older files load with none.
##   5  a clothing item has a "layer" (GarmentItem.LAYERS). In an older file every one is plain clothes, which is
##      how they were worn then, so nothing made before looks different.
##   6  the colors are the game's fixed list (GameColors), so the file has no color list of its own; an item's sets of
##      colors are its "palettes" (before: "colourways"), and a worn entry names a "palette". American spelling in the
##      keys. An older file is brought up to this by WardrobeUpgrade as it is read: every color it used becomes the
##      nearest of the list.
##   7  a saved character has a "hair_color" and an "eye_color" of its own (owner, 2026-12: "treat hair like skin"): a
##      natural one by name, or one of the game's colors. The hair and an eye set's iris follow them (the color
##      references "@hair", "@eye"). Nothing is converted, at the owner's word (no files to keep): an older file
##      opens with every character's hair brown and eyes brown.
##   8  the colored part of an eye is its "iris" in an eye set's cells and palettes (it was "pupil"; a black pupil is
##      drawn in the middle of it now, the same in every eye). An older file's "pupil" is read as the iris.
##   9  facial hair is a saved character's own values (owner, 2026-12): "mustache", "sideburns", "goatee", "cheeks",
##      each none, stubble, short, medium or long. There are no facial hair items: an older file's are left out as it
##      is read, and its characters are clean-shaven until set (nothing is converted, at the owner's word).
##  10  a held item may have a "hang" (where it hangs from when carried, and how it turns there), and a saved character
##      carries held items at three spots: "left_hip_id", "right_hip_id", "back_id", each with a palette. An older
##      file opens with nothing carried, and its items hang from their grips.
##  11  a saved character has glasses of its own (GlassesSettings): "glasses" (none, round, square),
##      "glasses_thickness", "glasses_lenses", "glasses_frame", "glasses_lens". An older file opens with none.
##  12  a saved character has a mask of its own (MaskSettings): "mask" (none, full_face), "mask_pattern" (plain,
##      hockey), "mask_color". An older file opens with none.
##  13  the Misc tab's things (owner, 2026-12): "gas_mask_palettes" ({name: {part: color}}, MaskSettings.GAS_ROLES)
##      and "mask_textures" ({name: painted texture}, MaskPaint); a saved character's "mask_pattern" is its
##      "mask_texture" (plain, hockey, or a texture's name), and it has a "mask_palette" for a gas mask. An older file
##      opens with the starter palettes and textures, and its characters' patterns are their textures.
##  14  hair is a saved character's own values (owner, 2026-12; HairSettings): "cut_top", "cut_sides", "cut_back",
##      "cut_nape" (a length for each area of the scalp), "hair_front", "hair_back", "hair_on_top", and "hair_tie" (the
##      color of a ponytail's tie). There are no hair items: an older file's are left out as it is read, and a
##      character that wore one has a stock style in its place (a ponytail or a bun if the item had that shape,
##      otherwise a short cut; bald if it covered nothing, stubble if colored as stubble), keeping the tie's color and
##      a hair color of the item's own. An outfit's entries for hair items are left out too.

## The file's format name, from when the characters were voxels; kept so that every wardrobe file saved since still
## opens (lowpoly/ checks it too).
const FORMAT := "voxel_wardrobe"
const VERSION := 14                 ## 14: hair is the character's values (13: gas mask palettes, mask textures; 12: masks...)
const DEFAULT_EXTENSION := "vxwardrobe.json"

signal changed

## item id -> GarmentItem, clothing, features AND held items. One namespace, so an id is
## unique across them all and the assembler finds any the same way.
var items: Dictionary = {}

## eye set id -> EyeSet
var eye_sets: Dictionary = {}

## outfit name -> Array of {"item": id, "palette": name}
var outfits: Dictionary = {}

## character id -> CharacterDef: saved characters, made in the Preview tab and built by the game (GameCharacter)
var characters: Dictionary = {}

## The gas mask's palettes, made on the Misc tab: name -> {part: color name} (MaskSettings.GAS_ROLES). A character
## with a gas mask names one.
var gas_palettes: Dictionary = {}

## The full-face mask's painted textures, made on the Misc tab: name -> {"colors", "rows"} (MaskPaint). A character
## with a full-face mask names one, or a built-in texture (MaskSettings.BUILT_IN_TEXTURES), whose names are not used.
var mask_textures: Dictionary = {}

var path: String = ""
var dirty: bool = false


## A wardrobe with starter content, the game's standard open eye among it.
static func create_default() -> Wardrobe:
	var w := Wardrobe.new()
	w._add_starter_clothes()
	w._add_starter_features()
	var standard := EyeSet.standard()
	w.eye_sets[standard.id] = standard
	w._add_starter_characters()
	w._add_starter_masks()
	w.dirty = false
	return w


## The Misc tab's starters: four gas mask palettes, two painted textures.
func _add_starter_masks() -> void:
	for name in MaskSettings.STARTER_GAS_PALETTES:
		gas_palettes[name] = MaskSettings.clean_palette(MaskSettings.STARTER_GAS_PALETTES[name])
	mask_textures = MaskPaint.starters()


func _add_starter_clothes() -> void:
	var tunic := GarmentItem.create("tunic", "Tunic", "top")
	tunic.roles = ["cloth", "trim"]
	tunic.palettes = {
		"default": {"cloth": "teal 2", "trim": "cool gray 4"},
		"rust": {"cloth": "brown 2", "trim": "brown 5"},
	}
	# Left side only: mirror is on, so the right side follows.
	for key in ["upper_chest.L.F", "upper_chest.L.B", "lower_chest.L.F",
			"lower_chest.L.B", "belly.L.F", "belly.L.B"]:
		tunic.set_region(key, "cloth", 1)
	tunic.set_region("collar.L.F", "trim", 1)
	tunic.set_region("collar.L.B", "trim", 1)
	tunic.set_region("shoulder.L", "cloth", 1)
	tunic.set_region("upper_arm.L", "cloth", 1)
	tunic.set_region("waist.L.F", "trim", 1)
	tunic.set_region("waist.L.B", "trim", 1)
	add_item(tunic)

	# Skin-tight (bulk 0) is the norm for trousers (owner): slender legs, the
	# classic sprite look, and a top's hem then reads as worn over them. Bulk
	# is for legwear meant to look thick; rule 8 keeps the legs apart either way.
	# The waist is theirs too (a waistband), so under a top that stops short
	# (the shirt) no skin shows; a top that covers the waist stands over it.
	# Knee and ankle are a trim role in the cloth's own color: in a dark one
	# they read as garters (owner's review); a palette can still set them apart.
	var trousers := GarmentItem.create("trousers", "Trousers", "bottom")
	trousers.roles = ["cloth", "trim"]
	trousers.palettes = {
		"default": {"cloth": "warm gray 3", "trim": "warm gray 3"},
		"denim": {"cloth": "blue 3", "trim": "blue 3"},
	}
	for key in ["waist.L.F", "waist.L.B", "hips.L.F", "hips.L.B", "upper_thigh.L", "lower_thigh.L", "shin.L"]:
		trousers.set_region(key, "cloth", 0)
	trousers.set_region("knee.L", "trim", 0)
	trousers.set_region("ankle.L", "trim", 0)
	add_item(trousers)

	var boots := GarmentItem.create("boots", "Boots", "feet")
	boots.edge_style = GarmentItem.EdgeStyle.HARD
	boots.roles = ["leather"]
	boots.palettes = {"default": {"leather": "blue 1"}}
	boots.set_region("foot.L", "leather", 1)
	boots.set_region("ankle.L", "leather", 1)
	add_item(boots)

	# A plain shirt, skin-tight like the trousers: what a bib or straps go over.
	var shirt := GarmentItem.create("shirt", "Shirt", "top")
	shirt.roles = ["cloth"]
	shirt.palettes = {"default": {"cloth": "cool gray 4"}, "rust": {"cloth": "brown 2"}}
	for key in ["upper_chest.L.F", "upper_chest.L.B", "lower_chest.L.F", "lower_chest.L.B",
			"belly.L.F", "belly.L.B", "collar.L.F", "collar.L.B", "shoulder.L", "upper_arm.L"]:
		shirt.set_region(key, "cloth", 0)
	add_item(shirt)

	# Overalls are not a garment but an outfit of three pieces in one color
	# (owner's idea): trousers, this bib, and the suspenders. Each is useful on
	# its own. The bib is zones only -- waist, belly and the front of the lower
	# chest -- and draws above tops so it shows over a shirt. Skin-tight, so
	# under a thick top it is hidden: raise its bulk to wear it over one.
	var bib := GarmentItem.create("bib", "Bib", "other")
	bib.roles = ["cloth"]
	bib.palettes = {"default": {"cloth": "blue 3"}, "bone": {"cloth": "cool gray 4"}}
	for key in ["waist.L.F", "waist.L.B", "belly.L.F", "belly.L.B", "lower_chest.L.F"]:
		bib.set_region(key, "cloth", 0)
	add_item(bib)

	# Suspenders: a pair of shoulder straps, placed on each chest by the strap
	# generator. An accessory, so they draw over tops and under a thick coat.
	var suspenders := GarmentItem.create("suspenders", "Suspenders", "accessory")
	suspenders.roles = ["strap"]
	suspenders.palettes = {"default": {"strap": "brown 2"}, "denim": {"strap": "blue 3"}}
	suspenders.add_special("straps")
	add_item(suspenders)

	# A dress is not a garment but an outfit (owner): a top and a skirt in one
	# color, which assemble into exactly the figure a one-piece dress would.
	# Skirts are always their own items, so each also goes with any other top.
	#
	# The bodice is the top half: it ends at the waist with a trim line.
	var bodice := GarmentItem.create("bodice", "Bodice", "top")
	bodice.roles = ["cloth", "trim"]
	bodice.palettes = {
		"default": {"cloth": "purple 2", "trim": "cool gray 4"},
		"moss": {"cloth": "olive 2", "trim": "cool gray 4"},
	}
	for key in ["upper_chest.L.F", "upper_chest.L.B", "lower_chest.L.F",
			"lower_chest.L.B", "belly.L.F", "belly.L.B", "shoulder.L"]:
		bodice.set_region(key, "cloth", 1)
	for key in ["collar.L.F", "collar.L.B", "waist.L.F", "waist.L.B"]:
		bodice.set_region(key, "trim", 1)
	add_item(bodice)

	# A skirt item is the hips in cloth plus the skirt shape. Its waistband is
	# on, so under a top that stops short (the shirt) no skin shows at the waist
	# (the trousers' waist does the same).
	var skirt := _skirt_item("skirt", "Skirt", {"length": "to_shin"})
	skirt.palettes = {
		"default": {"cloth": "purple 2", "hem": "brown 5"},
		"moss": {"cloth": "olive 2", "hem": "blue 1"},
		"ink": {"cloth": "blue 1", "hem": "brown 2"},
	}

	# The asymmetric skirt: hem slanted up to the character's left, and the
	# front wrapped open on that side so the leg shows. The lower half of a
	# toga, or of a dress cut that way.
	var wrap := _skirt_item("wrap_skirt", "Wrap skirt",
		{"length": "to_ankle", "slant": 4, "opening": "wrap", "side": "left"})
	wrap.palettes = {
		"default": {"cloth": "cool gray 4", "hem": "brown 5"},
		"plum": {"cloth": "purple 2", "hem": "brown 5"},
	}

	# One shoulder covered, the other bare: mirror is off and each side has
	# its own regions. With the wrap skirt in the same color it is a toga.
	var drape := GarmentItem.create("one_shoulder_top", "One-shoulder top", "top")
	drape.mirror = false
	drape.roles = ["cloth"]
	drape.palettes = {"default": {"cloth": "cool gray 4"}, "plum": {"cloth": "purple 2"}}
	for key in ["upper_chest.L.F", "upper_chest.L.B", "shoulder.L",
			"lower_chest.L.F", "lower_chest.L.B", "belly.L.F", "belly.L.B",
			"waist.L.F", "waist.L.B",
			"lower_chest.R.F", "lower_chest.R.B", "belly.R.F", "belly.R.B",
			"waist.R.F", "waist.R.B"]:
		drape.set_region(key, "cloth", 1)
	add_item(drape)

	# A robe, again as two pieces: a long-sleeved top with a sash at the
	# waist, and a long skirt open down the front over whatever is worn below.
	var robe_top := GarmentItem.create("robe_top", "Robe top", "top")
	robe_top.roles = ["cloth", "trim"]
	robe_top.palettes = {
		"default": {"cloth": "blue 1", "trim": "brown 2"},
		"moss": {"cloth": "olive 2", "trim": "brown 5"},
	}
	for key in ["upper_chest.L.F", "upper_chest.L.B", "lower_chest.L.F",
			"lower_chest.L.B", "belly.L.F", "belly.L.B", "shoulder.L",
			"upper_arm.L", "elbow.L", "forearm.L"]:
		robe_top.set_region(key, "cloth", 1)
	for key in ["collar.L.F", "collar.L.B", "waist.L.F", "waist.L.B"]:
		robe_top.set_region(key, "trim", 1)
	add_item(robe_top)

	var robe_skirt := _skirt_item("robe_skirt", "Robe skirt",
		{"length": "to_ankle", "opening": "front"})
	robe_skirt.palettes = {
		"default": {"cloth": "blue 1", "hem": "brown 2"},
		"moss": {"cloth": "olive 2", "hem": "brown 5"},
	}

	# A cloak: a hood and a cape, both anchored, plus a collar of regions.
	var cloak := GarmentItem.create("cloak", "Hooded cloak", "back")              # outerwear, as anything worn on the back
	cloak.roles = ["cloth", "lining", "hem"]
	cloak.palettes = {"default": {"cloth": "blue 1", "lining": "brown 2", "hem": "warm gray 3"}}
	cloak.set_region("collar.L.F", "cloth", 1)
	cloak.set_region("collar.L.B", "cloth", 1)
	cloak.add_special("cape")
	var hood_at := cloak.add_special("hood")
	cloak.set_special_param(hood_at, "raised", false)
	add_item(cloak)

	outfits["everyday"] = [
		{"item": "boots", "palette": "default"},
		{"item": "trousers", "palette": "default"},
		{"item": "tunic", "palette": "default"},
	]
	outfits["traveling"] = [
		{"item": "boots", "palette": "default"},
		{"item": "cloak", "palette": "default"},
		{"item": "trousers", "palette": "default"},
		{"item": "tunic", "palette": "rust"},
	]
	outfits["dress"] = [
		{"item": "boots", "palette": "default"},
		{"item": "bodice", "palette": "default"},
		{"item": "skirt", "palette": "default"},
	]
	outfits["toga"] = [
		{"item": "one_shoulder_top", "palette": "default"},
		{"item": "wrap_skirt", "palette": "default"},
	]
	outfits["robe"] = [
		{"item": "boots", "palette": "default"},
		{"item": "trousers", "palette": "default"},
		{"item": "robe_top", "palette": "default"},
		{"item": "robe_skirt", "palette": "default"},
	]
	outfits["shirt and suspenders"] = [
		{"item": "boots", "palette": "default"},
		{"item": "trousers", "palette": "default"},
		{"item": "shirt", "palette": "default"},
		{"item": "suspenders", "palette": "default"},
	]
	outfits["overalls"] = [
		{"item": "boots", "palette": "default"},
		{"item": "trousers", "palette": "denim"},
		{"item": "shirt", "palette": "default"},
		{"item": "bib", "palette": "default"},
		{"item": "suspenders", "palette": "denim"},
	]


## A skirt-only item: the hips in cloth, and the skirt shape with these
## settings (anything left out keeps the generator's default).
func _skirt_item(id: String, label: String, settings: Dictionary) -> GarmentItem:
	var item := GarmentItem.create(id, label, "bottom")
	item.roles = ["cloth", "hem"]
	item.set_region("hips.L.F", "cloth", 1)
	item.set_region("hips.L.B", "cloth", 1)
	var at := item.add_special("skirt")
	for key in settings.keys():
		item.set_special_param(at, String(key), settings[key])
	add_item(item)
	return item


func _add_starter_features() -> void:
	# (Hair and facial hair are no items: a character has a few values for each, HairSettings and FacialHairSettings.)
	# A face accessory: optional, hung under the chin, worn with facial hair or without.
	var long_beard := GarmentItem.create_feature("long_beard", "Long beard", "face_accessory")
	long_beard.roles = ["hair"]
	long_beard.palettes = {"default": {"hair": GameColors.REF_HAIR}}
	long_beard.add_special("long_beard")
	add_item(long_beard)


# -------------------------------------------------------------------- items --

func add_item(item: GarmentItem) -> void:
	items[item.id] = item
	mark_dirty()


func remove_item(item_id: String) -> void:
	items.erase(item_id)
	for outfit in outfits.keys():
		var worn: Array = outfits[outfit]
		for i in range(worn.size() - 1, -1, -1):
			if String((worn[i] as Dictionary)["item"]) == item_id:
				worn.remove_at(i)
	for character_id in characters.keys():
		(characters[character_id] as CharacterDef).drop_item(item_id)
	mark_dirty()


func item(item_id: String) -> GarmentItem:
	return items.get(item_id, null) as GarmentItem


## Ids of the items in one section -- clothing ("") or a feature slot -- by layer (clothing), draw
## order, then name, so lists are stable and read the same way every time.
func item_ids_by_draw_order(p_slot: String = GarmentItem.CLOTHES) -> Array[String]:
	var ids: Array[String] = []
	for k in items.keys():
		if (items[k] as GarmentItem).slot == p_slot:
			ids.append(String(k))
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ia: GarmentItem = items[a]
		var ib: GarmentItem = items[b]
		if ia.stack_order() != ib.stack_order():           # layer, then the kind's own order
			return ia.stack_order() < ib.stack_order()
		return ia.name.naturalnocasecmp_to(ib.name) < 0)
	return ids


func clothing_ids() -> Array[String]:
	return item_ids_by_draw_order(GarmentItem.CLOTHES)


func feature_ids(p_slot: String) -> Array[String]:
	return item_ids_by_draw_order(p_slot)


## The held items, by name.
func held_ids() -> Array[String]:
	return item_ids_by_draw_order(GarmentItem.HELD)


func unique_item_id(base: String) -> String:
	return _unique(base, items, "item")


func _unique(base: String, taken: Dictionary, fallback: String) -> String:
	var stem := base.to_snake_case()
	if stem.is_empty():
		stem = fallback
	if not taken.has(stem):
		return stem
	var n := 2
	while taken.has("%s_%d" % [stem, n]):
		n += 1
	return "%s_%d" % [stem, n]


# ----------------------------------------------------------------- eye sets --

func add_eye_set(eyes: EyeSet) -> void:
	eye_sets[eyes.id] = eyes
	mark_dirty()


func remove_eye_set(eye_set_id: String) -> void:
	eye_sets.erase(eye_set_id)
	mark_dirty()


func eye_set(eye_set_id: String) -> EyeSet:
	return eye_sets.get(eye_set_id, null) as EyeSet


func eye_set_ids() -> Array[String]:
	var out: Array[String] = []
	for k in eye_sets.keys():
		out.append(String(k))
	out.sort_custom(func(a: String, b: String) -> bool:
		return (eye_sets[a] as EyeSet).name.naturalnocasecmp_to(
			(eye_sets[b] as EyeSet).name) < 0)
	return out


func first_eye_set_id() -> String:
	var ids := eye_set_ids()
	return ids[0] if not ids.is_empty() else ""


func unique_eye_set_id(base: String) -> String:
	return _unique(base, eye_sets, "eyes")


# ------------------------------------------------------------------- colors --

## The light/mid/dark triple an item role resolves to in a palette.
func tones_for(item_id: String, palette: String, role: String) -> Array[Color]:
	var it := item(item_id)
	if it == null:
		return GameColors.garment_tones(Color.MAGENTA)
	return GameColors.garment_tones(GameColors.color(it.color_name_for(palette, role)))


## An eye role's flat color in an eye set's palette, for a character with this eye color (a role that follows the
## eye color takes it). Eyes are not toned: shading so small a feature would only muddy it.
func eye_role_color(eye_set_id: String, palette: String, role: String, eye_color: String = GameColors.DEFAULT_EYE) -> Color:
	var eyes := eye_set(eye_set_id)
	if eyes == null:
		return Color.MAGENTA
	var used := palette if eyes.palettes.has(palette) else eyes.first_palette()
	var named := eyes.color_name_for(used, role)
	return GameColors.eye_color(eye_color) if named == GameColors.REF_EYE else GameColors.color(named)


## Rename one of an item's palettes, and with it every mention of it: in the saved outfits and on the saved
## characters, so that whatever wore it still does. False (and nothing changed) if it cannot be: no such item or
## palette, or the new name is empty or taken.
func rename_palette(item_id: String, old_name: String, new_name: String) -> bool:
	var it := item(item_id)
	if it == null or new_name.is_empty() or not it.palettes.has(old_name) or it.palettes.has(new_name):
		return false
	var was_first := it.first_palette() == old_name     # what a wearer that names no palette is drawn in
	it.palettes[new_name] = it.palettes[old_name]
	it.palettes.erase(old_name)
	for name in outfits.keys():
		for entry in (outfits[name] as Array):
			var e: Dictionary = entry
			if String(e.get("item", "")) == item_id and String(e.get("palette", "")) == old_name:
				e["palette"] = new_name
	for character_id in characters.keys():
		(characters[character_id] as CharacterDef).rename_palette(item_id, old_name, new_name, was_first)
	mark_dirty()
	return true


# ------------------------------------------------------------------ outfits --

func outfit_names() -> Array[String]:
	var out: Array[String] = []
	for k in outfits.keys():
		out.append(String(k))
	out.sort()
	return out


## An outfit as a list of {"item": id, "palette": name}, items missing from
## the wardrobe dropped.
func outfit(name: String) -> Array:
	var out: Array = []
	for entry in (outfits.get(name, []) as Array):
		var e: Dictionary = entry
		var item_id := String(e["item"])
		if not items.has(item_id):
			continue
		var it: GarmentItem = items[item_id]
		var palette := String(e.get("palette", it.first_palette()))
		if not it.has_palette(palette):
			palette = it.first_palette()
		out.append({"item": item_id, "palette": palette})
	return out


func save_outfit(name: String, worn: Array) -> void:
	var copy: Array = []
	for entry in worn:
		var e: Dictionary = entry
		copy.append({"item": String(e["item"]), "palette": String(e["palette"])})
	copy.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a["item"]) < String(b["item"]))
	outfits[name] = copy
	mark_dirty()


func remove_outfit(name: String) -> void:
	outfits.erase(name)
	mark_dirty()


# --------------------------------------------------------------- characters --

func add_character(who: CharacterDef) -> void:
	characters[who.id] = who
	mark_dirty()


func remove_character(character_id: String) -> void:
	characters.erase(character_id)
	mark_dirty()


func character(character_id: String) -> CharacterDef:
	return characters.get(character_id, null) as CharacterDef


## Ids of the saved characters, by name.
func character_ids() -> Array[String]:
	var out: Array[String] = []
	for k in characters.keys():
		out.append(String(k))
	out.sort_custom(func(a: String, b: String) -> bool:
		return (characters[a] as CharacterDef).name.naturalnocasecmp_to((characters[b] as CharacterDef).name) < 0)
	return out


func unique_character_id(base: String) -> String:
	return _unique(base, characters, "character")


## A few characters to start from, one in each starter outfit that makes a whole look: examples of what a saved
## character holds, and something for the game to build by id from the first run.
func _add_starter_characters() -> void:
	var traveler := CharacterDef.create("traveler", "Traveler")
	traveler.body_id = "female_average"
	traveler.head_shape = "oval"
	traveler.skin_tone = "tan"
	traveler.hair_color = "black"
	traveler.set_hair(HairSettings.style_values("Ponytail"))
	traveler.worn = outfit("traveling")
	add_character(traveler)

	var farmer := CharacterDef.create("farmer", "Farmer")
	farmer.body_id = "male_heavy"
	farmer.head_shape = "round"
	farmer.skin_tone = "light"
	farmer.hair_color = "brown"
	farmer.set_hair(HairSettings.style_values("Short back and sides"))
	for area in FacialHairSettings.PARTS:                # a full beard: every area, grown out half a step
		farmer.set(area, "medium")
	farmer.worn = outfit("overalls")
	add_character(farmer)

	var elder := CharacterDef.create("elder", "Elder")
	elder.body_id = "male_short"
	elder.head_shape = "strong"
	elder.skin_tone = "brown"
	elder.hair_color = "gray"                            # balding: gray round the sides, and his beard and his brows
	elder.set_hair(HairSettings.style_values("Balding"))
	elder.accessory_id = "long_beard"
	elder.worn = outfit("robe")
	add_character(elder)

	var villager := CharacterDef.create("villager", "Villager")
	villager.body_id = "female_slim"
	villager.head_shape = "heart"
	villager.skin_tone = "pale"
	villager.set_hair(HairSettings.style_values("Bob with bangs"))
	villager.hair_color = "auburn"
	villager.worn = outfit("dress")
	add_character(villager)


# ------------------------------------------------------------- masks (Misc) --

## The gas mask palettes' names, in order.
func gas_palette_names() -> Array[String]:
	var out: Array[String] = []
	for k in gas_palettes.keys():
		out.append(String(k))
	out.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return out


## The palette a gas mask naming `wanted` is drawn in: that one, or the first ("" with none at all).
func gas_palette_for(wanted: String) -> String:
	if gas_palettes.has(wanted):
		return wanted
	var names := gas_palette_names()
	return names[0] if not names.is_empty() else ""


## The painted textures' names, in order (the built-in ones are not among them).
func mask_texture_names() -> Array[String]:
	var out: Array[String] = []
	for k in mask_textures.keys():
		out.append(String(k))
	out.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return out


## A name that a new gas mask palette or painted texture may take: not empty, not taken in `taken`, and for a texture
## not a built-in one's. "" if it may.
func why_not_name(name: String, taken: Dictionary, texture: bool) -> String:
	if name.is_empty():
		return "Type a name first."
	if taken.has(name) or (texture and (name.to_lower() in MaskSettings.BUILT_IN_TEXTURES)):
		return "There is already one named %s." % name
	return ""


## Rename a gas mask palette, and every character's mention of it. False if it cannot be (why_not_name).
func rename_gas_palette(old_name: String, new_name: String) -> bool:
	if not gas_palettes.has(old_name) or not why_not_name(new_name, gas_palettes, false).is_empty():
		return false
	var was_first := gas_palette_for("") == old_name
	gas_palettes[new_name] = gas_palettes[old_name]
	gas_palettes.erase(old_name)
	for character_id in characters.keys():
		var c: CharacterDef = characters[character_id]
		if c.mask_palette == old_name or (was_first and c.mask_palette.is_empty()):
			c.mask_palette = new_name
	mark_dirty()
	return true


## Rename a painted texture, and every character's mention of it. False if it cannot be (why_not_name).
func rename_mask_texture(old_name: String, new_name: String) -> bool:
	if not mask_textures.has(old_name) or not why_not_name(new_name, mask_textures, true).is_empty():
		return false
	mask_textures[new_name] = mask_textures[old_name]
	mask_textures.erase(old_name)
	for character_id in characters.keys():
		var c: CharacterDef = characters[character_id]
		if c.mask_texture == old_name:
			c.mask_texture = new_name
	mark_dirty()
	return true


# --------------------------------------------------------------- JSON I/O ---

func to_json() -> Dictionary:
	var clothes_out := {}
	var held_out := {}
	var features_out := {}
	for slot in GarmentItem.FEATURE_SLOTS:
		features_out[slot] = {}
	for item_id in items.keys():
		var it: GarmentItem = items[item_id]
		if it.is_held():
			held_out[String(item_id)] = it.to_json()
		elif it.is_feature():
			if not features_out.has(it.slot):
				features_out[it.slot] = {}
			(features_out[it.slot] as Dictionary)[String(item_id)] = it.to_json()
		else:
			clothes_out[String(item_id)] = it.to_json()

	var eyes_out := {}
	for set_id in eye_sets.keys():
		eyes_out[String(set_id)] = (eye_sets[set_id] as EyeSet).to_json()

	var outfits_out := {}
	for name in outfits.keys():
		var worn: Array = []
		for entry in (outfits[name] as Array):
			var e: Dictionary = entry
			worn.append({"item": String(e["item"]), "palette": String(e["palette"])})
		outfits_out[String(name)] = worn

	var characters_out := {}
	for character_id in characters.keys():
		characters_out[String(character_id)] = (characters[character_id] as CharacterDef).to_json()

	var gas_out := {}
	for name in gas_palettes.keys():
		gas_out[String(name)] = MaskSettings.clean_palette(gas_palettes[name])
	var textures_out := {}
	for name in mask_textures.keys():
		textures_out[String(name)] = MaskPaint.clean(mask_textures[name])

	return {
		"format": FORMAT,
		"version": VERSION,
		"items": clothes_out,
		"features": features_out,
		"held_items": held_out,
		"eye_sets": eyes_out,
		"outfits": outfits_out,
		"characters": characters_out,
		"gas_mask_palettes": gas_out,
		"mask_textures": textures_out,
	}


## A character of a file from before version 14 wore a hair item: values stand for it (HairSettings.from_old_item),
## and what its colors said is kept. The tie keeps its color. Hair in a color of its own (not the character's hair
## color) makes that the character's hair color; the brows stay as they were (from version 7 they took the
## character's color; before, there was none but the item's). Hair colored as stubble is stubble.
static func _from_old_hair(c: CharacterDef, it: GarmentItem, palette: String, version: int) -> void:
	if not it.has_palette(palette):
		palette = it.first_palette()
	var kinds: Array = []
	for sp in it.specials:
		kinds.append(String((sp as Dictionary).get("type", "")))
	var hair_color := ""
	for key in it.coverage.keys():
		hair_color = it.color_name_for(palette, String((it.coverage[key] as Dictionary)["role"]))
		break
	c.set_hair(HairSettings.from_old_item(kinds, not it.coverage.is_empty(), hair_color == GameColors.REF_STUBBLE))
	var tie := it.color_name_for(palette, "tie")
	if GameColors.has(tie):
		c.hair_tie = tie
	if not GameColors.is_reference(hair_color) and GameColors.is_hair(hair_color) and hair_color != c.hair_color:
		if version >= 7 and c.brow_hair.is_empty():
			c.brow_hair = c.hair_color
		c.hair_color = hair_color


static func from_json(data: Dictionary) -> Wardrobe:
	if String(data.get("format", "")) != FORMAT:
		push_error("not a wardrobe file (format is '%s')" % data.get("format", ""))
		return null
	var version := int(data.get("version", 0))
	if version > VERSION:
		push_error("wardrobe file version %d is newer than this build understands (%d)"
			% [version, VERSION])
		return null

	if version < WardrobeUpgrade.VERSION:
		data = WardrobeUpgrade.to_current(data)

	var w := Wardrobe.new()
	var dropped := {}                                    ## hair items of an older file: hair is no item now (version 14)
	var raw_items: Dictionary = data.get("items", {})
	for item_id in raw_items.keys():
		var raw: Dictionary = raw_items[item_id]
		# Version 1 kept hair among the clothes: those are left out, and so are an outfit's entries for them.
		if version < 2 and String(raw.get("category", "")) == "hair":
			dropped[String(item_id)] = true
			continue
		w.items[String(item_id)] = GarmentItem.from_json(String(item_id), raw, GarmentItem.CLOTHES)

	var raw_features: Dictionary = data.get("features", {})
	var old_hair := {}                                   ## before version 14: hair item id -> the item, as it was read
	if raw_features.get("hair") is Dictionary:
		for hair_id in (raw_features["hair"] as Dictionary).keys():
			dropped[String(hair_id)] = true
			if raw_features["hair"][hair_id] is Dictionary:
				old_hair[String(hair_id)] = GarmentItem.from_json(String(hair_id), raw_features["hair"][hair_id], "hair")
	for slot_name in raw_features.keys():
		if not GarmentItem.FEATURE_SLOTS.has(String(slot_name)):
			continue                                     # facial hair items (before version 9), hair items (before 14)
		var section: Dictionary = raw_features[slot_name]
		for item_id2 in section.keys():
			w.items[String(item_id2)] = GarmentItem.from_json(
				String(item_id2), section[item_id2], String(slot_name))

	var raw_held: Variant = data.get("held_items", {})          # version 4
	if raw_held is Dictionary:
		for item_id3 in (raw_held as Dictionary).keys():
			if raw_held[item_id3] is Dictionary:
				w.items[String(item_id3)] = GarmentItem.from_json(String(item_id3), raw_held[item_id3], GarmentItem.HELD)

	var raw_eyes: Dictionary = data.get("eye_sets", {})
	for set_id in raw_eyes.keys():
		w.eye_sets[String(set_id)] = EyeSet.from_json(String(set_id), raw_eyes[set_id])

	var raw_outfits: Dictionary = data.get("outfits", {})
	for name in raw_outfits.keys():
		var worn: Array = []
		for entry in (raw_outfits[name] as Array):
			var e: Dictionary = entry
			if dropped.has(String(e.get("item", ""))):
				continue
			worn.append({
				"item": String(e.get("item", "")),
				"palette": String(e.get("palette", GarmentItem.DEFAULT_PALETTE)),
			})
		w.outfits[String(name)] = worn

	var raw_characters: Variant = data.get("characters", {})       # version 3
	if raw_characters is Dictionary:
		for character_id in (raw_characters as Dictionary).keys():
			var raw_one: Variant = raw_characters[character_id]
			if raw_one is Dictionary:
				var c := CharacterDef.from_json(String(character_id), raw_one)
				var wore := String((raw_one as Dictionary).get("hair_id", ""))
				if version < 14 and old_hair.has(wore):
					_from_old_hair(c, old_hair[wore], String((raw_one as Dictionary).get("hair_palette", "")), version)
				w.characters[String(character_id)] = c

	# Version 13. An older file has neither: it opens with the starters.
	if data.get("gas_mask_palettes") is Dictionary and data.get("mask_textures") is Dictionary:
		for name in (data["gas_mask_palettes"] as Dictionary).keys():
			w.gas_palettes[String(name)] = MaskSettings.clean_palette(data["gas_mask_palettes"][name])
		for name in (data["mask_textures"] as Dictionary).keys():
			if not (String(name).to_lower() in MaskSettings.BUILT_IN_TEXTURES):
				w.mask_textures[String(name)] = MaskPaint.clean(data["mask_textures"][name])
	else:
		w._add_starter_masks()

	w.dirty = false
	return w


static func load_from(p_path: String) -> Wardrobe:
	var data := JsonIO.read_dict(p_path)
	if data.is_empty():
		return null
	var w := Wardrobe.from_json(data)
	if w != null:
		w.path = p_path
	return w


## Save to `path`, or to a new path. Returns "" on success, else the error.
func save_to(p_path: String = "") -> String:
	var target := p_path if not p_path.is_empty() else path
	if target.is_empty():
		return "no path to save to"
	var err := JsonIO.write_dict(target, to_json())
	if not err.is_empty():
		return err
	path = target
	dirty = false
	changed.emit()
	return ""


## The serialized text, for the unsaved-changes check and the round-trip test.
func to_text() -> String:
	return JsonIO.to_text(to_json())


func mark_dirty() -> void:
	dirty = true
	changed.emit()


func display_path() -> String:
	if path.is_empty():
		return "(unsaved wardrobe)"
	return path.get_file()
