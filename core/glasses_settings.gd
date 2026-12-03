@tool
class_name GlassesSettings
extends RefCounted

## Glasses are a character's own values (owner, 2026-12: "these simple options will be sufficient, we don't need any
## other 'builder' for glasses"), as its facial hair is: a frame shape, a thickness, lenses, and the colors of the frame
## and of a tinted or solid lens, each one of the game's colors. LowpolyGlasses builds them; CharacterDef keeps them.
##
##   style       none, round or square
##   thickness   thin or thick
##   lenses      none; clear (see-through, a faint sheen); tinted (see-through, in the lens color); solid (the lens
##               color, opaque)
##
## Clear lenses are the starting choice (owner: "Assume clear lenses for now"; maybe highly reflective in the end).

const NONE := "none"
const STYLES: Array[String] = ["none", "round", "square"]
const THICKNESSES: Array[String] = ["thin", "thick"]
const LENSES: Array[String] = ["none", "clear", "tinted", "solid"]
const DEFAULT_THICKNESS := "thin"
const DEFAULT_LENSES := "clear"
const DEFAULT_FRAME := "warm gray 1"
const DEFAULT_LENS := "blue 4"
## A clear lens: this color, this much of it over what is behind.
const CLEAR_COLOR := "white"
const CLEAR_SHOWS := 0.2
## A tinted lens: its color, this much of it over what is behind.
const TINT_SHOWS := 0.45
## The frame colors offered first, before any of the game's colors.
const FRAME_CHOICES: Array[String] = ["warm gray 1", "brown 1", "flame 5", "cool gray 4"]
const FRAME_NAMES: Array[String] = ["near black", "brown", "gold", "silver"]
## The lens colors offered first.
const LENS_CHOICES: Array[String] = ["warm gray 2", "blue 4", "flame 4", "rose 4", "green 3"]
const LENS_NAMES: Array[String] = ["smoke", "blue", "amber", "rose", "green"]


static func label(value: String) -> String:
	return value.capitalize()


## The glasses as they are drawn: {style, thickness, lenses, frame, lens}, every value one there is (anything else
## falls back), or {} for none.
static func clean(raw: Dictionary) -> Dictionary:
	var style := String(raw.get("style", NONE))
	if not (style in STYLES) or style == NONE:
		return {}
	var thickness := String(raw.get("thickness", DEFAULT_THICKNESS))
	var lenses := String(raw.get("lenses", DEFAULT_LENSES))
	var frame := String(raw.get("frame", DEFAULT_FRAME))
	var lens := String(raw.get("lens", DEFAULT_LENS))
	return {"style": style, "thickness": thickness if thickness in THICKNESSES else DEFAULT_THICKNESS,
		"lenses": lenses if lenses in LENSES else DEFAULT_LENSES,
		"frame": frame if GameColors.has(frame) else DEFAULT_FRAME, "lens": lens if GameColors.has(lens) else DEFAULT_LENS}


## In words, for the character's summary: "none", or "round, thin, clear lenses, warm gray 1 frame".
static func describe(settings: Dictionary) -> String:
	var g := clean(settings)
	if g.is_empty():
		return "none"
	var lenses := "no lenses" if g["lenses"] == "none" else "%s lenses" % g["lenses"]
	if g["lenses"] in ["tinted", "solid"]:
		lenses = "%s %s lenses" % [g["lenses"], g["lens"]]
	return "%s, %s, %s, %s frame" % [g["style"], g["thickness"], lenses, g["frame"]]
