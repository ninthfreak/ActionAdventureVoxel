@tool
class_name SpecialItem
extends RefCounted

## Special shapes: pieces the region-and-bulk system cannot express -- skirts, capes, straps, hoods, and
## shapes of their own fixed at a place on the figure (a ponytail, a bun, horns, pauldrons) (SPEC.md
## section 7.4). An item can carry several, alongside its regions; each has a few settings, and lengths are named by
## body bands ("to the knee"), not heights.
##
## This is the table of them: their names, their settings and their defaults, from which the editor builds its
## controls (a new type needs no editor change). The low-poly figure builds them (core/lowpoly/: LowpolyShapes for
## straps, skirt and cape, LowpolyHood, LowpolyDrawn for the shapes of their own).
##
## The voxel figure's drawn shape ("shape": cells drawn in a box at an anchor) has no low-poly form. The owner chose
## fixed types with settings instead (2026-11). An old file's drawn shape under the chin becomes a long beard, one at
## the nape a ponytail (GarmentItem.from_json); any other is kept in the file, with its drawing, and not drawn.
##
## An open front, a shirt's collar and a tie (owner, 2026-12, for a suit) are cut into the front of the torso
## (LowpolyFront): a V with lapels and the fronts parted below its button, a band round the neck with or without points,
## a necktie or a bow tie.
##
## The long beard was a type too, worn as a face accessory, until 2026-12: a beard is the character's own now (two
## values, CharacterDef.beard_hang and beard_tip), and an older file's long beard becomes them as it is read
## (GameFile.from_json).

const OPENINGS: Array[String] = ["none", "wrap", "front"]
const SIDES: Array[String] = ["left", "right"]
const MAX_SLANT := 6

## Where an old drawn shape hung from: name -> label (kept so that its settings still read in the editor).
const ANCHORS := {
	"crown": "Top of the head",
	"brow": "Forehead, just above the eyes",
	"face": "Face, at the bottom row of the eyes",
	"chin": "Under the chin, hanging down",
	"nape": "Back of the head, level with the eyes",
	"shoulder": "Top of the shoulder (both sides when mirrored)",
	"chest": "Front of the chest",
	"back": "Middle of the back",
	"waist_front": "Front of the waist",
	"waist_back": "Back of the waist",
	"hip": "Side of the hip (both sides when mirrored)",
	"wrist": "Outside of the wrist (both sides when mirrored)",
	"ankle": "Outside of the ankle (both sides when mirrored)",
}


## The types an item can be given. The old drawn shape is not among them: it is only read from old files.
static func types() -> Array[String]:
	return ["skirt", "cape", "hood", "straps", "ponytail", "bun", "horns", "pauldrons", "armor", "front", "collar", "tie"]


## The shapes of their own.
const OWN_SHAPES: Array[String] = ["ponytail", "bun", "horns", "pauldrons"]
## The type a long beard was, before it was the character's own (it is read from older files only).
const OLD_BEARD := "long_beard"
const BUN_POSITIONS: Array[String] = ["top", "back", "nape"]
## An open front's V reaches the chest, the belly or the waist, or it is open to the hem, its fronts hanging apart; a collar is a band, has points, or is open; a tie.
const DEPTHS: Array[String] = ["to_chest", "to_belly", "to_waist", "to_hem"]
const COLLARS: Array[String] = ["band", "points", "open"]
const TIES: Array[String] = ["necktie", "bow"]
## A role's starting color, in roles_of: the color the item's first role has in each palette (a lapel or a collar starts
## in the item's own cloth).
const SAME_AS_ITEM := ""


## The roles a type colors, by name, with the color a new one starts in. The figure reads these names, so an item
## with the type needs each of them: adding the type adds any it lacks, and the editor will not rename or remove one
## while the item has the type (a renamed "hem" would leave a cape's hem with no color).
static func roles_of(type: String) -> Dictionary:
	match type:
		"skirt", "cape": return {"cloth": "warm gray 3", "hem": GameColors.DEFAULT}
		"hood": return {"cloth": "warm gray 3", "lining": "brown 2"}
		"straps": return {"strap": "brown 2"}
		"bun": return {"hair": GameColors.REF_HAIR}
		"ponytail": return {"hair": GameColors.REF_HAIR, "tie": "brown 2"}
		"horns": return {"horn": "cool gray 4"}
		"pauldrons": return {"plate": "cool gray 2"}
		"armor": return {"plate": "cool gray 2", "back": "warm gray 1", "strap": "warm gray 1"}
		"front": return {"lapel": SAME_AS_ITEM}
		"collar": return {"collar": SAME_AS_ITEM}
		"tie": return {"tie": "red 3"}
	return {}


## Types that hang clear of the figure. They are placed after everything else that is worn, in draw order among
## themselves, so a skirt clears boots put on "after" it.
static func hangs_clear(type: String) -> bool:
	return type in ["skirt", "cape"]


## Whether the low-poly figure builds this type yet.
static func is_built(type: String) -> bool:
	return type in ["skirt", "cape", "straps", "hood", "armor", "front", "collar", "tie"] or type in OWN_SHAPES


static func display_name(type: String) -> String:
	match type:
		"hood": return "Hood"
		"skirt": return "Skirt"
		"cape": return "Cape"
		"shape": return "Drawn shape (old)"
		"straps": return "Shoulder straps"
		"long_beard": return "Long beard (old)"
		"ponytail": return "Ponytail"
		"bun": return "Bun"
		"horns": return "Horns"
		"pauldrons": return "Pauldrons"
		"armor": return "Body armor"
		"front": return "Open front"
		"collar": return "Shirt collar"
		"tie": return "Tie"
	return type


## Where a type attaches, in words, for the editor. An old drawn shape's anchor is a setting, so the caller passes
## the settings to get its actual anchor.
static func anchor_description(type: String, params: Dictionary = {}) -> String:
	match type:
		"hood": return "Up: over the head. Down: a collar on the back."
		"ponytail": return "Tied at the back of the head, hanging clear."
		"bun": return "On top, at the back, or at the nape."
		"horns": return "A pair, from the forehead."
		"pauldrons": return "One on each shoulder, bending with the arm."
		"skirt": return "From the waist line; laid afresh in every pose."
		"cape": return "From the shoulders; laid afresh in every pose."
		"shape": return "Not drawn on this figure."
		"straps": return "Over both shoulders, front to back."
		"armor": return "A stiff panel on the chest, on shoulder straps, its sides open."
		"front": return "A V from the neck, lapels, and the fronts parted below the button."
		"collar": return "Round the neck, over the shirt."
		"tie": return "Down the front of the shirt, under a waistcoat or jacket."
	return ""


## Settings for the editor, so a new special type does not need any editor changes. Each entry:
##   {"name", "label", "type": "int"|"bool"|"enum"|"cells", "default", "min", "max" (int), "options" (enum),
##    "hint"}
static func param_spec(type: String) -> Array:
	match type:
		"skirt": return [
			{"name": "length", "label": "Length", "type": "enum", "default": "to_knee",
				"options": ["to_seat", "to_knee", "to_shin", "to_ankle"],
				"hint": "To the seat: a tailcoat's tails, with an open front on the same item"},
			{"name": "flare", "label": "Flare", "type": "int", "default": 1, "min": 0, "max": 3,
				"hint": "How much wider the hem is than the hips"},
			{"name": "panels", "label": "Panels", "type": "enum", "default": "four", "options": ["two", "four"],
				"hint": "Four: one cloth all round. Two: a front and a back, the sides open"},
			{"name": "slant", "label": "Hem slant", "type": "int", "default": 0, "min": 0, "max": MAX_SLANT,
				"hint": "How far the hem rises across the skirt. 0 is level"},
			{"name": "opening", "label": "Opening", "type": "enum", "default": "none", "options": OPENINGS,
				"hint": "Wrap shows one leg. Front opens down the middle, like a robe"},
			{"name": "side", "label": "Side", "type": "enum", "default": "left", "options": SIDES,
				"hint": "The character's own left or right: where the hem rises and the wrap opens"},
			{"name": "waistband", "label": "Waistband", "type": "bool", "default": true},
			{"name": "hem_trim", "label": "Hem in its own color", "type": "bool", "default": true},
		]
		"cape": return [
			{"name": "length", "label": "Length", "type": "enum", "default": "to_knee",
				"options": ["to_waist", "to_knee", "to_ankle"]},
			{"name": "width", "label": "Width", "type": "enum", "default": "shoulders",
				"options": ["narrow", "shoulders", "wide"]},
			{"name": "flare", "label": "Flare", "type": "int", "default": 1, "min": 0, "max": 3},
			{"name": "hem_trim", "label": "Hem in its own color", "type": "bool", "default": true},
		]
		"hood": return [
			{"name": "raised", "label": "Up (over the head)", "type": "bool", "default": true},
			{"name": "depth", "label": "Looseness", "type": "int", "default": 1, "min": 1, "max": 3,
				"hint": "How far the hood stands off the head"},
			{"name": "opening", "label": "Face opening", "type": "int", "default": 1, "min": 0, "max": 3,
				"hint": "How far past the eye box the opening reaches"},
			{"name": "lined", "label": "Separate lining color", "type": "bool", "default": false},
			{"name": "brim", "label": "Brim", "type": "int", "default": 1, "min": 0, "max": 3,
				"hint": "How far it comes forward over the brows"},
			{"name": "fullness", "label": "Fullness at the back", "type": "int", "default": 1, "min": 0, "max": 3},
			{"name": "peak", "label": "Peak", "type": "int", "default": 0, "min": 0, "max": 3,
				"hint": "0 is a round top; 3 draws it up and back to a point"},
			{"name": "cowl_length", "label": "Cowl length", "type": "int", "default": 1, "min": 0, "max": 3,
				"hint": "How far it comes down over the shoulders (lowered: its collar)"},
		]
		"shape": return [
			{"name": "anchor", "label": "Anchored at", "type": "enum", "default": "chest", "options": anchor_names()},
			{"name": "wrap", "label": "Wrap onto the surface", "type": "bool", "default": true,
				"hint": "On: follows the body's curve. Off: keeps its own shape."},
			{"name": "mirror", "label": "Mirror onto the other side", "type": "bool", "default": true},
			# the drawing itself: kept in the file, not edited with a control
			{"name": "cells", "label": "Shape", "type": "cells", "default": []},
		]
		"ponytail": return [
			{"name": "height", "label": "Height", "type": "int", "default": 1, "min": 0, "max": 3,
				"hint": "0 at the nape, 3 at the crown"},
			{"name": "length", "label": "Length", "type": "int", "default": 3, "min": 1, "max": 5},
			{"name": "thickness", "label": "Thickness", "type": "int", "default": 2, "min": 1, "max": 3},
			{"name": "tie", "label": "Tie in its own color", "type": "bool", "default": true},
		]
		"bun": return [
			{"name": "position", "label": "Position", "type": "enum", "default": "back", "options": BUN_POSITIONS},
			{"name": "size", "label": "Size", "type": "int", "default": 2, "min": 1, "max": 3},
		]
		"horns": return [
			{"name": "length", "label": "Length", "type": "int", "default": 2, "min": 1, "max": 5},
			{"name": "curve", "label": "Curve", "type": "int", "default": 1, "min": 0, "max": 3,
				"hint": "0 straight up, 3 swept back"},
			{"name": "spread", "label": "Spread", "type": "int", "default": 1, "min": 0, "max": 3},
			{"name": "thickness", "label": "Thickness", "type": "int", "default": 2, "min": 1, "max": 3},
		]
		"pauldrons": return [
			{"name": "size", "label": "Size", "type": "int", "default": 2, "min": 1, "max": 3},
			{"name": "drop", "label": "Drop", "type": "int", "default": 1, "min": 0, "max": 3,
				"hint": "How far down the arm"},
		]
		"straps": return [
			{"name": "width", "label": "Strap width", "type": "int", "default": 1, "min": 1, "max": 2},
		]
		"armor": return [
			{"name": "length", "label": "Length", "type": "enum", "default": "to_belly", "options": ["to_chest", "to_belly", "to_waist"],
				"hint": "To the belly: it stops over the belt. To the waist: it covers it"},
			{"name": "thick", "label": "Thickness", "type": "int", "default": 2, "min": 1, "max": 3},
			{"name": "back", "label": "Back", "type": "enum", "default": "mesh", "options": ["mesh", "panel", "straps"],
				"hint": "Mesh: thin and close. Panel: like the front. Straps: nothing but the straps"},
		]
		"front": return [
			{"name": "depth", "label": "V down to", "type": "enum", "default": "to_belly", "options": DEPTHS,
				"hint": "Where the V ends: the lowest button. To hem: open all the way, the two sides hanging apart"},
			{"name": "lapels", "label": "Lapels", "type": "int", "default": 2, "min": 0, "max": 3,
				"hint": "0 none, 1 narrow, 2 usual, 3 wide. They roll back from the V, in their own color"},
			{"name": "cutaway", "label": "Parted below the button", "type": "int", "default": 2, "min": 0, "max": 3,
				"hint": "How far apart the fronts are at the waist. 0: closed. A skirt on the item parts as far"},
		]
		"collar": return [
			{"name": "style", "label": "Collar", "type": "enum", "default": "points", "options": COLLARS,
				"hint": "Band: round the neck. Points: a pointed collar. Open: the points spread, the neck open"},
		]
		"tie": return [
			{"name": "kind", "label": "Tie", "type": "enum", "default": "necktie", "options": TIES,
				"hint": "Worn on a shirt; a waistcoat or a jacket goes over it"},
		]
	return []


static func anchor_names() -> Array[String]:
	var out: Array[String] = []
	for key in ANCHORS.keys():
		out.append(String(key))
	return out


static func default_params(type: String) -> Dictionary:
	var out := {}
	for entry in param_spec(type):
		var e: Dictionary = entry
		var value: Variant = e["default"]
		# A fresh copy: a shared default array would be one shape's cells drawn into every new shape.
		if value is Array:
			value = (value as Array).duplicate(true)
		out[String(e["name"])] = value
	return out


## Fill in anything the stored settings are missing, so an item saved before a setting existed still builds.
static func with_defaults(type: String, params: Dictionary) -> Dictionary:
	var out := default_params(type)
	for key in params.keys():
		if out.has(key):
			out[key] = params[key]
	return out
