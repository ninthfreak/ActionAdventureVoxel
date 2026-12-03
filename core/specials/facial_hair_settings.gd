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
## (Before, a facial hair item had four parts, each on or off, and one length for all of them; and before that one
## "style". Both made a maker of what is a few values.)

const NONE := "none"
const PARTS: Array[String] = ["mustache", "sideburns", "goatee", "cheeks"]
const LENGTHS: Array[String] = ["stubble", "short", "medium", "long"]
## What an area can be set to, shortest first.
const CHOICES: Array[String] = ["none", "stubble", "short", "medium", "long"]


static func part_label(part: String) -> String:
	return part.capitalize()


static func length_label(length: String) -> String:
	return length.capitalize()


## Values for the four areas with nothing unknown in them: {area: length}, an area that has none left out.
static func clean(values: Dictionary) -> Dictionary:
	var out := {}
	for part in PARTS:
		var length := String(values.get(part, NONE))
		if LENGTHS.has(length):
			out[part] = length
	return out


## In words, for a summary: "mustache long, goatee short", or "none".
static func describe(values: Dictionary) -> String:
	var said: Array[String] = []
	var had := clean(values)
	for part in PARTS:
		if had.has(part):
			said.append("%s %s" % [part, had[part]])
	if said.size() == PARTS.size():
		var first := String(had[PARTS[0]])
		var same := true
		for part in PARTS:
			same = same and String(had[part]) == first
		if same:
			return "full beard, %s" % first
	return ", ".join(said) if not said.is_empty() else "none"
