@tool
class_name FacialHairSettings
extends RefCounted

## Facial hair is the character's own (owner, 2026-12: "beards are supposed to be values of the face area which say
## what length the hair is there"): for each of four areas of the face, how long the hair is there. There is no
## facial hair item and nothing to make: a character has four values (CharacterDef), and the low-poly figure grows
## them from the head's own polygons (LowpolyFacialHair).
##
##   the areas   mustache, sideburns, goatee, cheeks (the rest of a beard, between the sideburns and the goatee)
##   none        bare skin
##   stubble     a tint over the skin, flush with the face, in the stubble color (from the skin and the hair color)
##   short       the hair color, opaque, still flush
##   medium      grown out by half a step of bulk
##   long        grown out by a whole step
##
## The mustache also has a shape (owner, 2026-12): full (the usual), toothbrush (a short block under the nose, the
## corners of the mouth bare), pencil (a thin line), walrus (wide and low, over the mouth). It means nothing while the
## mustache is none.
##
## (Before, a facial hair item had four parts, each on or off, and one length for all of them; and before that one
## "style". Both made a maker of what is a few values.)

const NONE := "none"
const PARTS: Array[String] = ["mustache", "sideburns", "goatee", "cheeks"]
const LENGTHS: Array[String] = ["stubble", "short", "medium", "long"]
## What an area can be set to, shortest first.
const CHOICES: Array[String] = ["none", "stubble", "short", "medium", "long"]
## The mustache's shapes (LowpolyFacialHair.MUSTACHES), the usual first.
const MUSTACHE_SHAPES: Array[String] = ["full", "toothbrush", "pencil", "walrus"]
const DEFAULT_SHAPE := "full"
## A beard that hangs below the chin (owner, 2026-12): how far (0 none, 1 to 5; LowpolyDrawn.beard_length), and its tip
## (0 blunt to 3 pointed, or 4 spreading). With hair on the cheeks it grows from the whole jaw, otherwise from the chin.
const HANG_MAX := 5
const TIP_MAX := 4
const DEFAULT_TIP := 2
## The tip that does not narrow: from the cheeks it goes out in straight lines to a broad end, as Karl Marx's and
## Ultron's human form's do (owner, 2026-12: "Their beards just go out"). It needs hair on the cheeks: from the chin a
## beard with it is drawn blunt (and the menu grays it out there).
const SPREADING := 4
## Where a beard of each hang reaches, on an average body, for the menu.
const HANG_WORDS: Array[String] = ["None", "Upper chest", "Chest", "Lower chest", "Belly", "Waist"]
const TIP_WORDS: Array[String] = ["Blunt", "Tapered", "Narrow", "Pointed", "Spreading"]
## The tips in the menu's order: the broadest end first.
const TIP_ORDER: Array[int] = [4, 0, 1, 2, 3]


## The tip a beard is drawn with: spreading from the chin is drawn blunt.
static func drawn_tip(values: Dictionary, tip: int) -> int:
	var t := clampi(tip, 0, TIP_MAX)
	return 0 if t == SPREADING and not clean(values).has("cheeks") else t


static func part_label(part: String) -> String:
	return part.capitalize()


static func length_label(length: String) -> String:
	return length.capitalize()


static func shape_label(shape: String) -> String:
	return shape.capitalize()


## A mustache shape, or the usual one if it is not one of them.
static func clean_shape(shape: String) -> String:
	return shape if MUSTACHE_SHAPES.has(shape) else DEFAULT_SHAPE


## Values for the four areas with nothing unknown in them: {area: length}, an area that has none left out.
static func clean(values: Dictionary) -> Dictionary:
	var out := {}
	for part in PARTS:
		var length := String(values.get(part, NONE))
		if LENGTHS.has(length):
			out[part] = length
	return out


## A beard that hangs, in words, for a summary: "a beard to the chest, from the jaw, tapered", or "" for none.
static func describe_hang(values: Dictionary, hang: int, tip: int) -> String:
	if hang < 1:
		return ""
	return "a beard to the %s, from the %s, %s" % [HANG_WORDS[clampi(hang, 1, HANG_MAX)].to_lower(),
		"jaw" if clean(values).has("cheeks") else "chin", TIP_WORDS[drawn_tip(values, tip)].to_lower()]


## In words, for a summary: "mustache long, goatee short", "toothbrush mustache short", or "none". shape: the
## mustache's.
static func describe(values: Dictionary, shape: String = DEFAULT_SHAPE) -> String:
	var said: Array[String] = []
	var had := clean(values)
	shape = clean_shape(shape)
	for part in PARTS:
		if had.has(part):
			var word := part if part != "mustache" or shape == DEFAULT_SHAPE else "%s mustache" % shape
			said.append("%s %s" % [word, had[part]])
	if said.size() == PARTS.size() and shape == DEFAULT_SHAPE:
		var first := String(had[PARTS[0]])
		var same := true
		for part in PARTS:
			same = same and String(had[part]) == first
		if same:
			return "full beard, %s" % first
	return ", ".join(said) if not said.is_empty() else "none"
