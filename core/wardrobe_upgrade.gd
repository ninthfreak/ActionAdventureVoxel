@tool
class_name WardrobeUpgrade
extends RefCounted

## Brings a wardrobe file from before version 6 up to it, as it is read (Wardrobe.from_json), so that the classes
## that read a file know only today's keys. Nothing is changed on disk until the wardrobe is saved.
##
## What changed at version 6:
##   - The colors became the game's one fixed list (GameColors, Resurrect 64). An older file had a list of its own,
##     under "palette": any names, any values. Every color it used becomes a color of the fixed list: a starter
##     color still at its starter value becomes the color it was re-picked as by hand (STARTER); any other becomes
##     the nearest of the list (GameColors.nearest). Skin tones are untouched.
##   - An item's and an eye set's sets of colors are its "palettes" (before: "colourways", for a short while
##     "colorways"), and whatever wears one names its "palette" (an outfit's entry, a saved character's).
##   - American spelling in what the file itself spells: the layer "armor", facial hair's "mustache".

## The file version this brings an older file up to. (Version 7 added a character's own hair and eye color, which
## converts nothing.)
const VERSION := 6

## The starter colors of the old list: their value then, and the color of the list each was re-picked as.
const STARTER := {
	"ink": ["262a3a", "blue 1"],
	"bone": ["e2dbc6", "cool gray 4"],
	"rust": ["a65430", "brown 2"],
	"ochre": ["c6963a", "brown 5"],
	"moss": ["607046", "olive 2"],
	"teal": ["3a747c", "teal 2"],
	"slate": ["60687c", "warm gray 3"],
	"plum": ["68425e", "purple 2"],
	"denim": ["426096", "blue 3"],
	"eye_white": ["fafaf8", "white"],
	"eye_dark": ["14141a", "warm gray 1"],
	"lid": ["462618", "purple 1"],
	"eye_blue": ["3a68aa", "blue 3"],
	"eye_amber": ["b07828", "brown 3"],
	"hair_black": ["221e22", "warm gray 1"],
	"hair_brown": ["62422c", "olive 1"],
	"hair_auburn": ["8c4628", "brown 2"],
	"hair_fair": ["d6b878", "brown 5"],
	"hair_gray": ["a0a0a4", "cool gray 3"],
	"hair_grey": ["a0a0a4", "cool gray 3"],          # as the file spelled it before the spelling changed
}

## A key as an older file may spell it -> the key today.
const PALETTES_WAS: Array[String] = ["colourways", "colorways"]
const PALETTE_WAS: Array[String] = ["colourway", "colorway"]
const VALUES_WAS := {"armour": "armor"}
const SETTINGS_WAS := {"moustache": "mustache"}


## The file's data as version 6 would have written it. `data` is not changed.
static func to_current(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	var names := color_names(out.get("palette", {}))
	out.erase("palette")

	for section in ["items", "held_items", "eye_sets"]:
		var raw: Variant = out.get(section, {})
		if raw is Dictionary:
			for id in (raw as Dictionary).keys():
				if raw[id] is Dictionary:
					_item(raw[id], names)
	var features: Variant = out.get("features", {})
	if features is Dictionary:
		for slot in (features as Dictionary).keys():
			if features[slot] is Dictionary:
				for id in (features[slot] as Dictionary).keys():
					if features[slot][id] is Dictionary:
						_item(features[slot][id], names)

	var outfits: Variant = out.get("outfits", {})
	if outfits is Dictionary:
		for name in (outfits as Dictionary).keys():
			_worn(outfits[name])

	var characters: Variant = out.get("characters", {})
	if characters is Dictionary:
		for id in (characters as Dictionary).keys():
			if characters[id] is Dictionary:
				_character(characters[id], names)
	return out


## Old color name -> the name of the color of the fixed list it becomes, for every color of an old file's own list.
static func color_names(old_list: Variant) -> Dictionary:
	var out := {}
	if not (old_list is Dictionary):
		return out
	for key in (old_list as Dictionary).keys():
		var name := String(key)
		var value := String(old_list[key]).trim_prefix("#").to_lower()
		if STARTER.has(name) and String(STARTER[name][0]) == value:
			out[name] = String(STARTER[name][1])
		elif value.is_valid_html_color():
			out[name] = GameColors.nearest(Color.html(value))
	return out


## One old color name as it is now. A reference ("@hair") is kept; so is a name the old list did not have, which
## showed magenta then and does still.
static func _color(name: String, names: Dictionary) -> String:
	if GameColors.is_reference(name):
		return name
	return String(names.get(name, name))


## An item or an eye set: its palettes under today's key, in today's colors; its layer and its shapes' settings in
## today's spelling.
static func _item(raw: Dictionary, names: Dictionary) -> void:
	for was in PALETTES_WAS:
		if raw.has(was):
			if not raw.has("palettes"):
				raw["palettes"] = raw[was]
			raw.erase(was)
	var palettes: Variant = raw.get("palettes", {})
	if palettes is Dictionary:
		for palette in (palettes as Dictionary).keys():
			var set_for: Variant = palettes[palette]
			if set_for is Dictionary:
				for role in (set_for as Dictionary).keys():
					set_for[role] = _color(String(set_for[role]), names)
	if raw.has("layer") and VALUES_WAS.has(String(raw["layer"])):
		raw["layer"] = VALUES_WAS[String(raw["layer"])]
	var specials: Variant = raw.get("specials", [])
	if specials is Array:
		for entry in specials:
			var params: Variant = (entry as Dictionary).get("params", {}) if entry is Dictionary else null
			if params is Dictionary:
				for was in SETTINGS_WAS.keys():
					if (params as Dictionary).has(was):
						params[SETTINGS_WAS[was]] = params[was]
						(params as Dictionary).erase(was)


## A list of worn entries: each names its "palette".
static func _worn(list: Variant) -> void:
	if not (list is Array):
		return
	for entry in list:
		if not (entry is Dictionary):
			continue
		for was in PALETTE_WAS:
			if (entry as Dictionary).has(was):
				if not (entry as Dictionary).has("palette"):
					entry["palette"] = entry[was]
				(entry as Dictionary).erase(was)


## A saved character: "hair_colourway" and the like are "hair_palette"; what it wears; and the color its brows
## follow.
static func _character(raw: Dictionary, names: Dictionary) -> void:
	for key in raw.keys():
		for was in PALETTE_WAS:
			if String(key).ends_with("_" + was):
				var now := String(key).trim_suffix(was) + "palette"
				if not raw.has(now):
					raw[now] = raw[key]
				raw.erase(key)
	_worn(raw.get("worn", []))
	if raw.has("brow_hair") and not String(raw["brow_hair"]).is_empty():
		raw["brow_hair"] = _color(String(raw["brow_hair"]), names)
