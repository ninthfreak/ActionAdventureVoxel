@tool
class_name HairSettings
extends RefCounted

## Hair is the character's own (owner, 2026-12), as facial hair is: a few values, with no hair item and nothing to
## make. A character has seven values and a tie color (CharacterDef), and the low-poly figure builds them
## (LowpolyHair): the cut, the front and a bob from the head's own polygons, what hangs and what stands on top on the
## dressed figure.
##
##   the cut     how long the hair is on each of four areas of the scalp (cut_top, cut_sides, cut_back, cut_nape):
##                 top     above the hairline, over the crown
##                 sides   from the temples back, above and behind the ears
##                 back    the back of the head, down to the bottom of the ears
##                 nape    under that, down the back of the neck
##               none      bare skin
##               stubble   a tint over the skin, flush with it, in the stubble color
##               buzz      the hair color, opaque, still flush
##               short     grown out by half a step of bulk
##               medium    by a whole step
##               long      by two
##   hair_front  bangs: the top's hair brought down over the forehead (straight, swept, parted, spiky). It needs
##               hair on top that stands off the head: short or longer
##   hair_back   a bob, shoulder length or long hair, which hang from the head; a ponytail or a bun. Hair that hangs
##               covers the sides and the back: they are long under it, whatever the cut says
##   hair_on_top spikes (they need hair on top that stands off the head), or a crest along the middle of the head
##
## A stock style (STYLES) is nothing more than a named set of these values: choosing one sets them, and they can
## be changed afterwards. (Before, a hair style was an item made in a Hair tab by painting the head's regions, which
## are too coarse for a hairline: every style was a helmet.)

const NONE := "none"
const AREAS: Array[String] = ["top", "sides", "back", "nape"]
## The values, as CharacterDef's fields are named.
const KEYS: Array[String] = ["cut_top", "cut_sides", "cut_back", "cut_nape", "hair_front", "hair_back", "hair_on_top"]
const CUT_KEYS: Array[String] = ["cut_top", "cut_sides", "cut_back", "cut_nape"]
const LENGTHS: Array[String] = ["stubble", "buzz", "short", "medium", "long"]
## How far each length stands out, in steps of bulk.
const STEPS := {"stubble": 0.0, "buzz": 0.0, "short": 0.5, "medium": 1.0, "long": 2.0}
## The lengths that stand off the head.
const STANDS: Array[String] = ["short", "medium", "long"]
const FRONTS: Array[String] = ["straight", "swept", "parted", "spiky"]
const BACKS: Array[String] = ["bob", "shoulder", "long", "ponytail", "bun"]
## The backs that hang from the head.
const HANGS: Array[String] = ["bob", "shoulder", "long"]
const ON_TOP: Array[String] = ["spikes", "crest"]
## What each value can be set to, "none" first.
const CHOICES := {
	"cut_top": ["none", "stubble", "buzz", "short", "medium", "long"],
	"cut_sides": ["none", "stubble", "buzz", "short", "medium", "long"],
	"cut_back": ["none", "stubble", "buzz", "short", "medium", "long"],
	"cut_nape": ["none", "stubble", "buzz", "short", "medium", "long"],
	"hair_front": ["none", "straight", "swept", "parted", "spiky"],
	"hair_back": ["none", "bob", "shoulder", "long", "ponytail", "bun"],
	"hair_on_top": ["none", "spikes", "crest"],
}
const DEFAULT_TIE := "brown 2"      ## the color of a ponytail's tie, unless the character says another
const DRAW_ORDER := 70              ## hair's place among what claims the head (facial hair: 65)
const OWNER := "hair"               ## what the figure's polygons name as the one that made them
const START_STYLE := "Short back and sides"    ## what a new character has, and what an older file's hair item becomes

const _SHORT := {"cut_top": "medium", "cut_sides": "short", "cut_back": "short", "cut_nape": "buzz"}
const _FULL := {"cut_top": "long", "cut_sides": "long", "cut_back": "long", "cut_nape": "medium"}
## The stock styles, in the order offered: [name, the values that are not "none"].
const STYLES := [
	["Bald", {}],
	["Buzz cut", {"cut_top": "buzz", "cut_sides": "buzz", "cut_back": "buzz", "cut_nape": "buzz"}],
	["Short back and sides", {"cut_top": "medium", "cut_sides": "short", "cut_back": "short", "cut_nape": "buzz"}],
	["Fade", {"cut_top": "medium", "cut_sides": "stubble", "cut_back": "stubble", "cut_nape": "stubble"}],
	["Undercut, swept", {"cut_top": "long", "hair_front": "swept"}],
	["Balding", {"cut_sides": "short", "cut_back": "short", "cut_nape": "short"}],
	["Spiky", {"cut_top": "medium", "cut_sides": "short", "cut_back": "short", "cut_nape": "buzz", "hair_front": "spiky",
		"hair_on_top": "spikes"}],
	["Mohawk", {"cut_sides": "stubble", "cut_back": "stubble", "cut_nape": "stubble", "hair_on_top": "crest"}],
	["Bob with bangs", {"cut_top": "long", "cut_sides": "long", "cut_back": "long", "cut_nape": "medium",
		"hair_front": "straight", "hair_back": "bob"}],
	["Shoulder length", {"cut_top": "long", "cut_sides": "long", "cut_back": "long", "cut_nape": "medium",
		"hair_front": "straight", "hair_back": "shoulder"}],
	["Long, parted", {"cut_top": "long", "cut_sides": "long", "cut_back": "long", "cut_nape": "medium",
		"hair_front": "parted", "hair_back": "long"}],
	["Ponytail", {"cut_top": "long", "cut_sides": "long", "cut_back": "long", "cut_nape": "medium",
		"hair_front": "swept", "hair_back": "ponytail"}],
	["Bun", {"cut_top": "long", "cut_sides": "long", "cut_back": "long", "cut_nape": "medium", "hair_back": "bun"}],
]
## What the back's shapes of their own are built with (SpecialItem's settings for a ponytail and a bun).
const OWN_SHAPES := {"ponytail": {"height": 1, "length": 3, "thickness": 2, "tie": true}, "bun": {"position": "back", "size": 2}}

const LABELS := {"cut_top": "Top", "cut_sides": "Sides", "cut_back": "Back", "cut_nape": "Nape", "hair_front": "Front",
	"hair_back": "Behind", "hair_on_top": "On top"}
const OPTION_LABELS := {"none": "None", "stubble": "Stubble", "buzz": "Buzz", "short": "Short", "medium": "Medium",
	"long": "Long", "straight": "Straight", "swept": "Swept", "parted": "Parted",
	"spiky": "Spiky", "bob": "Bob", "shoulder": "Shoulder length", "ponytail": "Ponytail", "bun": "Bun",
	"spikes": "Spikes", "crest": "Crest"}
const TIPS := {"cut_top": "Above the hairline, over the crown.", "cut_sides": "From the temples back, above and behind the ears.",
	"cut_back": "The back of the head, down to the bottom of the ears.", "cut_nape": "Under that, down the back of the neck.",
	"hair_front": "Bangs: the top's hair, brought down over the forehead.",
	"hair_back": "Hair that hangs from the head (a bob, shoulder length, long), a ponytail or a bun.",
	"hair_on_top": "Spikes on the top's hair, or a crest along the middle of the head."}


static func label(key: String) -> String:
	return String(LABELS.get(key, key.capitalize()))


## What a choice is called. A length on the back is the hair's length there ("Long"), and the same word for hair that
## hangs is "Long hair".
static func option_label(key: String, option: String) -> String:
	if key == "hair_back" and option == "long":
		return "Long hair"
	return String(OPTION_LABELS.get(option, option.capitalize()))


## The values as they were chosen, with every key present and anything unknown "none": what the controls show.
static func chosen(values: Dictionary) -> Dictionary:
	var out := {}
	for key in KEYS:
		var value := String(values.get(key, NONE))
		out[key] = value if (CHOICES[key] as Array).has(value) else NONE
	return out


## The values as they are built: every key present, and what does not apply left out (a front or spikes without
## hair standing on top; the cut's sides and back under hair that hangs, which are long; bangs and spikes under a mask,
## masked: every mask the game has covers the whole face, the forehead too, and the front spike's foot showed through
## its top edge; owner, 2026-12).
static func clean(values: Dictionary, masked: bool = false) -> Dictionary:
	var out := chosen(values)
	if HANGS.has(out["hair_back"]):
		out["cut_sides"] = "long"
		out["cut_back"] = "long"
	if not STANDS.has(out["cut_top"]):
		out["hair_front"] = NONE
		if out["hair_on_top"] == "spikes":
			out["hair_on_top"] = NONE
	if masked:
		out["hair_front"] = NONE
		if out["hair_on_top"] == "spikes":
			out["hair_on_top"] = NONE
	return out


## Why a choice does not apply with the other values as they are ("" if it does): a whole value (option ""), or one
## of its options. masked: the character wears a mask.
static func why_not(values: Dictionary, key: String, option: String = "", masked: bool = false) -> String:
	var v := chosen(values)
	var stands := STANDS.has(v["cut_top"])
	if (key == "cut_sides" or key == "cut_back") and HANGS.has(v["hair_back"]):
		return "%s covers the sides and the back of the head: the hair is long under it." % (
			"A bob" if v["hair_back"] == "bob" else "Hair that hangs")
	if key == "hair_front" and masked:
		return "The mask covers the forehead: bangs are left off under it."
	if key == "hair_front" and not stands:
		return "Bangs are the top's hair brought forward: set Top to short or longer first."
	if key == "hair_on_top" and option == "spikes" and masked:
		return "The mask's top edge would cut through them: spikes are left off under a mask."
	if key == "hair_on_top" and option == "spikes" and not stands:
		return "Spikes stand on the top's hair: set Top to short or longer first."
	return ""


## Whether these values put no hair on the figure at all.
static func is_bald(values: Dictionary) -> bool:
	var v := clean(values)
	for key in KEYS:
		if v[key] != NONE:
			return false
	return true


## Whether there is hair on the sides of the head (sideburns then run up into it).
static func on_sides(values: Dictionary) -> bool:
	return clean(values)["cut_sides"] != NONE


static func style_names() -> Array[String]:
	var out: Array[String] = []
	for style in STYLES:
		out.append(String(style[0]))
	return out


## A stock style's values, every key present ({} if there is no such style).
static func style_values(name: String) -> Dictionary:
	for style in STYLES:
		if String(style[0]) == name:
			return chosen(style[1])
	return {}


## The stock style these values are, as built ("" if none: a style of the character's own).
static func style_of(values: Dictionary) -> String:
	var mine := clean(values)
	for style in STYLES:
		if clean(style[1]) == mine:
			return String(style[0])
	return ""


## In words, for a summary: a stock style's name, or what is on each area and the parts.
static func describe(values: Dictionary) -> String:
	var style := style_of(values)
	if not style.is_empty():
		return style.to_lower()
	var v := clean(values)
	var said: Array[String] = []
	for area in AREAS:
		if v["cut_" + area] != NONE:
			said.append("%s %s" % [area, v["cut_" + area]])
	for key in ["hair_front", "hair_back", "hair_on_top"]:
		if v[key] != NONE:
			said.append(option_label(key, v[key]).to_lower())
	return ", ".join(said) if not said.is_empty() else "bald"


## The values that stand for a hair style of an older file (a hair item, made by painting regions): a ponytail or a
## bun if it had that shape, otherwise a short cut. An item that covered none of the head grew no hair there (bald,
## or only its shape); one colored as stubble was a shaved head (stubble wherever there was hair).
static func from_old_item(shapes: Array, covered: bool = true, stubble: bool = false) -> Dictionary:
	var out := style_values(START_STYLE)
	if shapes.has("ponytail"):
		out = style_values("Ponytail")
	elif shapes.has("bun"):
		out = style_values("Bun")
	if not covered or stubble:
		for key in CUT_KEYS:
			out[key] = "stubble" if covered else NONE
		out["hair_front"] = NONE
		out["hair_on_top"] = NONE
	return out
