@tool
class_name MaskSettings
extends RefCounted

## A mask is a character's own values (owner, 2026-12), as its glasses are: a style, a texture and a color (one of the
## game's colors), or for a gas mask, a palette. LowpolyMask builds it; CharacterDef keeps it.
##
##   style     none; full face: a flat mask from the forehead to under the chin, eye holes; or gas: a First World War
##             gas mask on the full-face mask's plates, round eyepieces of tinted glass, a huge ribbed filter can
##             (owner: "more First World War style, more exaggerated canister and tinted lenses"; "Huge can")
##   texture   the full-face mask's only: plain; hockey, black dots painted where a hockey mask has vents, not holes
##             ("hockey will just be one possible texture for it"; "treat it as a texture only"), built in; or a
##             painted texture, one of the game file's (MaskPaint), by name, made on the editor's Misc tab (owner:
##             "textures for plain face mask"). It was called the pattern.
##   color     the full-face mask's own color; a painted texture keeps its own colors over it.
##   palette   the gas mask's colors, one for each of its parts (GAS_ROLES: the mask, its straps, the eyepieces' rims,
##             their glass, the can, its bands): one of the game file's gas mask palettes, by name, made on the Misc tab
##             ("We'll handle the colors, including tint, with the palette system"). A gas mask has no other color.
##
## A mask is worn over the face: the face's brows and mouth, and glasses, are behind it (glasses are not drawn with
## it).

const NONE := "none"
const FULL_FACE := "full_face"
const GAS := "gas"
const STYLES: Array[String] = ["none", "full_face", "gas"]
const PLAIN := "plain"
const HOCKEY := "hockey"
## The textures every game file has, built in: not painted, and not to be edited, renamed or deleted.
const BUILT_IN_TEXTURES: Array[String] = ["plain", "hockey"]
const DEFAULT_TEXTURE := "plain"
const DEFAULT_COLOR := "white"
## The colors offered first, before any of the game's colors.
const COLOR_CHOICES: Array[String] = ["white", "cool gray 3", "warm gray 1", "red 2", "blue 3", "olive 1"]
const COLOR_NAMES: Array[String] = ["white", "gray", "near black", "red", "blue", "leather"]
## A gas mask's parts, each a color in its palette, and what they are called in the editor: the mask and its straps,
## the eyepieces' rims, their glass (see-through: its color tints the eye behind it, LowpolyMask.GLASS_SHOWS), the
## can and its bands.
const GAS_ROLES: Array[String] = ["mask", "strap", "rim", "glass", "can", "band"]
const GAS_ROLE_NAMES: Array[String] = ["Mask", "Straps", "Rims", "Glass", "Can", "Bands"]
## The gas mask's colors where the game file has no palette for it (and a palette's missing colors): the starter "army".
const DEFAULT_GAS_PALETTE := {"mask": "sage 2", "strap": "warm gray 2", "rim": "brown 5", "glass": "green 3",
	"can": "sage 3", "band": "sage 1"}
## The palettes a new game file starts with (as the Misc tab's mock-ups showed them).
const STARTER_GAS_PALETTES := {
	"army": {"mask": "sage 2", "strap": "warm gray 2", "rim": "brown 5", "glass": "green 3", "can": "sage 3", "band": "sage 1"},
	"gray": {"mask": "cool gray 2", "strap": "warm gray 2", "rim": "cool gray 4", "glass": "flame 5", "can": "cool gray 3",
		"band": "warm gray 3"},
	"black": {"mask": "warm gray 1", "strap": "warm gray 2", "rim": "brown 5", "glass": "teal 2", "can": "sage 1",
		"band": "warm gray 3"},
	"leather": {"mask": "olive 1", "strap": "brown 1", "rim": "brown 5", "glass": "olive 4", "can": "olive 2", "band": "brown 2"},
}


static func label(value: String) -> String:
	match value:
		FULL_FACE:
			return "Full face"
		GAS:
			return "Gas mask"
	return value.capitalize()


## A texture's name as the editor lists it: the built-in ones say so.
static func texture_label(value: String) -> String:
	match value:
		PLAIN:
			return "Plain"
		HOCKEY:
			return "Hockey (built in)"
	return value


## A gas mask palette with every part a color: those it names that are game colors, the rest the default's.
static func clean_palette(raw: Variant) -> Dictionary:
	var out := {}
	var given: Dictionary = raw if raw is Dictionary else {}
	for role in GAS_ROLES:
		var color := String(given.get(role, ""))
		out[role] = color if GameColors.has(color) else String(DEFAULT_GAS_PALETTE[role])
	return out


## The mask as it is drawn, every value one there is (anything else falls back), or {} for none:
##   full face  {style, texture, color}, and "paint" (MaskPaint.clean) for a painted texture: a texture that is not
##              built in is kept only with its paint (CharacterDef.mask_settings finds it in the game file)
##   gas        {style, palette: {role: color}} (clean_palette)
static func clean(raw: Dictionary) -> Dictionary:
	var style := String(raw.get("style", NONE))
	if not (style in STYLES) or style == NONE:
		return {}
	if style == GAS:
		return {"style": GAS, "palette": clean_palette(raw.get("palette", {}))}
	var color := String(raw.get("color", DEFAULT_COLOR))
	var out := {"style": style, "texture": DEFAULT_TEXTURE, "color": color if GameColors.has(color) else DEFAULT_COLOR}
	var texture := String(raw.get("texture", DEFAULT_TEXTURE))
	if texture in BUILT_IN_TEXTURES:
		out["texture"] = texture
	elif not texture.is_empty() and raw.get("paint") is Dictionary:
		out["texture"] = texture
		out["paint"] = MaskPaint.clean(raw["paint"])
	return out


## In words, for the character's summary: "none", "full face, plain, white" or "gas mask, army".
## `palette`: the gas mask palette's name, as the character names it.
static func describe(settings: Dictionary, palette: String = "") -> String:
	var m := clean(settings)
	if m.is_empty():
		return "none"
	if String(m["style"]) == GAS:
		return label(GAS).to_lower() + (", %s" % palette if not palette.is_empty() else "")
	return "%s, %s, %s" % [label(String(m["style"])).to_lower(), m["texture"], m["color"]]
