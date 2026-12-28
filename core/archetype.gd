@tool
class_name Archetype
extends RefCounted

## A kind of person the game makes many of (owner, 2026-12; SPEC.md section 7.8): a soldier, a farmer. Where a saved
## character (CharacterDef) is one person, an archetype is a recipe that rolls one: `roll` gives an ordinary
## CharacterDef, built and shown as any other, and the same number always gives the same person. The game keeps one
## number for each background character, not the character.
##
## Archetypes are kept in the game file (version 27; GameFile.archetypes, GameFile.roll), and the game builds a
## person from one (GameCharacter.setup_rolled). They are made on the editor's Archetypes tab.
##
## Groups. An archetype can stand under another (`parent`): it takes everything from the group above and says only
## what differs ("Soldier" > "Northern": this palette, these skin and hair colors). Rolling a group that has groups
## under it rolls one of them, each as common as it says (`common`).
##
## People. `people` says, for each aspect of a person (ASPECTS, in the order they are rolled), what it can be:
##     {"from": 60, "to": 100}        a number anywhere from one end to the other
##     [["pale", 3], ["tan", 1]]      one of these, each as common as its number
## A choice is a value of the character's field of that name (a number for NUMBERS, where it can also be a range;
## yes or no for SWITCHES; otherwise a word), or a set of the character's fields ({"mustache": "short"}; {} is no
## facial hair, which is always a set). A hair choice is a stock style's name, or the hair's values as a set. An
## aspect nobody names keeps the value a new character has; but genitals, which are then the same as the body type
## 19 times in 20 and the other kind the 20th (GENITALS_UNSAID).
##
## Kit. `kit` is a list of slots, filled in order: a name, where it goes (`at`: worn, or a hand, a hip, the back) and
## its choices, each a list of pieces ({"item": id, "palettes": [names]}) and how common; no pieces is nothing. A
## group's slot of the same name takes the place of the one above. `palettes`, on a group, narrows every piece's
## palettes to these names wherever the piece has one of them: a region's uniform color.
##
## Rules. Things that go together (owner: "prevent things like full beards on feminine bodies, or at least make them
## rare"). A rule has a `when`: {field: what it came out as} (a range for a number, a list of values, or one value),
## every one of which must hold for the person so far; it only looks back, at what was rolled before. Then one of:
##     "is": {aspect: what it can be}       the aspect is one of these instead, whatever any group says
##                                          (a senior's hair is gray or white)
##     "aspect": name, "not": [choices]     these choices of the aspect are never chosen, or with "times" less
##                                          often (RULE_TIMES: 0.1, a tenth as often, is rare; a buzz cut, rare on
##                                          a feminine body)
##     "aspect": name, "only": [choices]    the same for every choice but these (no facial hair but none)
##     "items": [ids]                       the same for every kit choice with one of these items (no skirt on a
##                                          masculine body; no sword at the hip with one in the hand)
## Never and the less often ones leave a group's own list as it is and only thin it, so a rule said once at the top holds for every
## group under it. The rules of the groups above come first; of two "is" rules that hold, the later is the one.
## (Not a check after the roll: that can only throw a person away and roll again, which cannot say "rare" and shifts
## everything else the roll decided.)
##
## Each aspect and each slot is rolled from the number, the group the person landed in and its own name: adding a
## hat to a roster changes nobody's face, and a northern soldier is not the southern one of the same number in
## another color. So "Soldier" number 5, landing in the north, is "Northern soldier" number 5.
##
## It makes no shape, so it has no twin in lowpoly/ (as the scale has none).

## The aspects of a person, in the order they are rolled. A rule's `when` names what was rolled before what it
## changes.
const ASPECTS: Array[String] = ["body_child", "body_short", "body_type", "body_build", "scale", "age_lines",
	"muscle", "genitals", "head_shape", "ears", "skin_tone", "hair_color", "eye_color", "eye_size", "long_lashes", "hair", "facial_hair",
	"glasses", "mask", "lids", "mouth"]
## The aspects that are numbers, and those that are yes or no; the rest are words, or sets of fields.
const NUMBERS: Array[String] = ["body_type", "body_build", "scale", "eye_size"]
const SWITCHES: Array[String] = ["body_child", "body_short", "long_lashes"]
const HAIR := "hair"
const FACIAL_HAIR := "facial_hair"
## How often the choices a rule names still happen, by the editor's word for it: rare a tenth as often, uncommon a
## third, less common two thirds (owner, 2026-12, of never and rare: "I'd like to add both "less common" and
## "uncommon" to that list"; and "2/3 and 1/3 are better than 1/2 and 1/4"). Never is no "times" at all. A file
## may hold any number: one written short (0.33) is read as its step, and the editor shows any other as the nearest.
const RULE_TIMES := {"rare": 0.1, "uncommon": 1.0 / 3.0, "less": 2.0 / 3.0}
const RULE_TIMES_NEAR := 0.01        ## a "times" this near a step is that step
## What a child never has (owner, 2026-12; LowpolyAssembler): the roll leaves these as a new character has them.
const CHILD_HAS_NO: Array[String] = ["age_lines", FACIAL_HAIR]
## Genitals (LowpolySkin; the shape at the front of the bare body). A choice is a kind (masculine, feminine, none)
## or one of two that are settled as the person is rolled, from the body type rolled before: "body", the same as
## the body type, and "other", the kind the body type does not have. A rolled person holds a kind, never one of
## those two, so a rule can ask what it came out as. Where no group and no rule says what they can be, they are
## GENITALS_UNSAID: the same as the body type 19 times in 20 (owner, 2026-12: "the rule should be that genitals
## follow body type 95% of the time"). The one aspect that does not keep a new character's value when nobody names
## it. A group that names it, or a rule's "is", says instead, as for any aspect.
const GENITALS := "genitals"
const GENITALS_OTHER := "other"
const GENITALS_CHOICES: Array[String] = [LowpolySkin.AS_BODY, GENITALS_OTHER, LowpolySkin.MASCULINE, LowpolySkin.FEMININE,
	LowpolySkin.NO_SHAPE]
const GENITALS_UNSAID := [[LowpolySkin.AS_BODY, 19.0], [GENITALS_OTHER, 1.0]]
## The fields a set of fields can give besides the character's words (CharacterDef.FIELDS): numbers.
const NUMBER_FIELDS: Array[String] = ["beard_hang", "beard_tip"]
## Where a slot's pieces go: worn, or the character's field for a hand or a carry spot.
const WORN := "worn"
const PLACES := {"right_hand": ["right_hand_id", "right_hand_palette"], "left_hand": ["left_hand_id", "left_hand_palette"],
	"left_hip": ["left_hip_id", "left_hip_palette"], "right_hip": ["right_hip_id", "right_hip_palette"],
	"back": ["back_id", "back_palette"]}

## The starter game file's: everyone, with the rules for what goes together, and a villager under it in the starter
## clothes. Examples of what an archetype holds, and something for the game to roll from the first run. How common
## a choice is, is one of the editor's five steps (HowCommon: 1 rare, 2 less, 4 usual, 8 more, 16 most); a file
## may hold any number, and the editor shows the nearest step.
const STARTERS := {
	"people": {
		"name": "People",
		"people": {
			"body_short": [[false, 16], [true, 1]],
			"body_type": {"from": 0, "to": 100},
			"body_build": [[{"from": 30, "to": 70}, 4], [{"from": 0, "to": 30}, 1], [{"from": 70, "to": 100}, 1]],
			"scale": [[0, 4], [-1, 2], [1, 2], [-2, 1], [2, 1]],
			"age_lines": [["none", 8], ["middle_aged", 4], ["senior", 2], ["elderly", 1]],
			"head_shape": [["round", 4], ["boxy", 4], ["diamond", 4], ["strong", 4], ["heart", 4]],
			"ears": [["usual", 8], ["small", 1], ["large", 1]],
			"skin_tone": [["pale", 4], ["light", 4], ["tan", 4], ["medium", 4], ["brown", 4], ["deep", 4]],
			"hair_color": [["black", 4], ["dark brown", 4], ["brown", 4], ["light brown", 2], ["dark blond", 1],
				["blond", 1], ["red", 1], ["auburn", 1]],
			"eye_color": [["brown", 4], ["hazel", 2], ["amber", 1], ["green", 1], ["blue", 2], ["gray", 1]],
			"eye_size": [[0, 4], [-1, 1], [1, 1]],
			"hair": [["Short back and sides", 4], ["Buzz cut", 1], ["Fade", 1], ["Undercut, swept", 1], ["Spiky", 1],
				["Bob with bangs", 2], ["Shoulder length", 2], ["Long, parted", 2], ["Ponytail", 2], ["Bun", 1]],
			"glasses": [["none", 16], ["round", 1], ["square", 1]],
		},
		"rules": [
			{"when": {"body_type": {"to": 50}}, "aspect": "facial_hair", "only": [{}]},
			{"when": {"body_type": {"from": 51}}, "items": ["skirt", "bodice"]},
			{"when": {"body_type": {"to": 40}}, "is": {"long_lashes": [[true, 4], [false, 4]]}},
			{"when": {"body_type": {"to": 40}}, "aspect": "hair", "times": 0.1,
				"not": ["Buzz cut", "Fade", "Undercut, swept", "Spiky", "Balding", "Bald", "Mohawk"]},
			{"when": {"body_type": {"from": 60}}, "aspect": "hair", "times": 0.1,
				"not": ["Bob with bangs", "Shoulder length", "Long, parted", "Bun"]},
			{"when": {"age_lines": ["senior", "elderly"]}, "is": {"hair_color": [["gray", 4], ["white", 4], ["dark brown", 1]]}},
			{"when": {"age_lines": ["elderly"], "body_type": {"from": 60}}, "is": {
				"hair": [["Balding", 4], ["Bald", 1], ["Short back and sides", 2]]}},
		],
	},
	"villager": {
		"name": "Villager", "parent": "people",
		"people": {
			"facial_hair": [[{}, 8],
				[{"mustache": "stubble", "sideburns": "stubble", "goatee": "stubble", "cheeks": "stubble"}, 2],
				[{"mustache": "short", "sideburns": "short", "goatee": "short", "cheeks": "short"}, 2],
				[{"mustache": "medium"}, 1]],
		},
		"kit": [
			{"slot": "clothes", "choices": [
				[[{"item": "tunic"}, {"item": "trousers", "palettes": ["default", "charcoal"]}], 4],
				[[{"item": "shirt", "palettes": ["default"]}, {"item": "trousers", "palettes": ["default", "denim"]},
					{"item": "suspenders", "palettes": ["default"]}], 2],
				[[{"item": "shirt"}, {"item": "trousers", "palettes": ["denim"]}, {"item": "bib", "palettes": ["default"]},
					{"item": "suspenders", "palettes": ["denim"]}], 2],
				[[{"item": "bodice", "palettes": ["default"]}, {"item": "skirt", "palettes": ["default"]}], 2],
				[[{"item": "bodice", "palettes": ["moss"]}, {"item": "skirt", "palettes": ["moss"]}], 2],
				[[{"item": "shirt"}, {"item": "skirt"}], 2]]},
			{"slot": "feet", "choices": [[[{"item": "boots"}], 4]]},
			{"slot": "cloak", "choices": [[[], 8], [[{"item": "cloak"}], 1]]},
		],
	},
}

var id: String = ""
var name: String = ""
## The group it stands under ("" for none), and how common it is among the groups there.
var parent: String = ""
var common: float = 1.0
var people: Dictionary = {}
var rules: Array = []
var kit: Array = []
var palettes: Array = []


static func create(p_id: String, p_name: String, p_parent: String = "") -> Archetype:
	var a := Archetype.new()
	a.id = p_id
	a.name = p_name
	a.parent = p_parent
	return a


# --------------------------------------------------------------- as a file --

## As the file holds it: only what it says. `from_json` reads it back the same.
func to_json() -> Dictionary:
	var out := {"name": name}
	if not parent.is_empty():
		out["parent"] = parent
	if not is_equal_approx(common, 1.0):
		out["common"] = JsonIO.normalize_numbers(common)
	if not people.is_empty():
		out["people"] = people.duplicate(true)
	if not rules.is_empty():
		out["rules"] = rules.duplicate(true)
	if not kit.is_empty():
		out["kit"] = kit.duplicate(true)
	if not palettes.is_empty():
		out["palettes"] = palettes.duplicate()
	return out


## Read one, keeping what can be understood and leaving out the rest, so a roll never trips over a file: an aspect
## that is none, a choice of the wrong kind for its aspect, a rule that does nothing, a slot with no name.
static func from_json(p_id: String, data: Dictionary) -> Archetype:
	var a := Archetype.new()
	a.id = p_id
	a.name = String(data.get("name", p_id)) if data.get("name") is String else p_id
	if a.name.is_empty():
		a.name = p_id
	a.parent = String(data["parent"]) if data.get("parent") is String else ""
	a.common = maxf(_number(data.get("common"), 1.0), 0.0)
	if data.get("people") is Dictionary:
		a.people = _clean_people(data["people"])
	if data.get("rules") is Array:
		for raw in (data["rules"] as Array):
			var rule := _clean_rule(raw)
			if not rule.is_empty():
				a.rules.append(rule)
	if data.get("kit") is Array:
		var seen := {}
		for raw in (data["kit"] as Array):
			var slot := _clean_slot(raw)
			if not slot.is_empty() and not seen.has(slot["slot"]):
				seen[slot["slot"]] = true
				a.kit.append(slot)
	if data.get("palettes") is Array:
		a.palettes = _words(data["palettes"])
	return a


## Every archetype in `data` ({id: its values}), by id, with every `parent` one that is there and no group under
## itself (`mend`).
static func all_from_json(data: Dictionary) -> Dictionary:
	var out := {}
	for key in data.keys():
		if data[key] is Dictionary:
			out[String(key)] = from_json(String(key), data[key])
	mend(out)
	return out


## Put right what a file could get wrong between groups: a group under one that is not there, or under itself by
## way of others, stands under none.
static func mend(all: Dictionary) -> void:
	for key in all.keys():
		var a: Archetype = all[key]
		var seen := {a.id: true}
		var at := a
		while not at.parent.is_empty():
			if not all.has(at.parent) or seen.has(at.parent):
				at.parent = ""
				break
			seen[at.parent] = true
			at = all[at.parent]


func duplicate_as(p_id: String, p_name: String) -> Archetype:
	var a := Archetype.from_json(p_id, to_json())
	a.name = p_name
	return a


## Whether two archetypes are the same, the id aside.
func same_as(other: Archetype) -> bool:
	return other != null and to_json() == other.to_json()


## An item was deleted from the game file: no piece and no rule names it any more. A choice that was only that item
## is nothing now.
func drop_item(item_id: String) -> void:
	for slot in kit:
		for choice in ((slot as Dictionary)["choices"] as Array):
			var pieces: Array = (choice as Array)[0]
			for i in range(pieces.size() - 1, -1, -1):
				if String((pieces[i] as Dictionary)["item"]) == item_id:
					pieces.remove_at(i)
	for i in range(rules.size() - 1, -1, -1):
		var rule: Dictionary = rules[i]
		if rule.has("items"):
			(rule["items"] as Array).erase(item_id)
			if (rule["items"] as Array).is_empty():
				rules.remove_at(i)


## One of an item's palettes was renamed: the pieces of that item that named it name the new one. (A group's own
## `palettes` are names any item may have, and are left as they are.)
func rename_palette(item_id: String, old_name: String, new_name: String) -> void:
	for slot in kit:
		for choice in ((slot as Dictionary)["choices"] as Array):
			for piece in ((choice as Array)[0] as Array):
				var named: Array = (piece as Dictionary).get("palettes", [])
				if String((piece as Dictionary)["item"]) == item_id and named.has(old_name):
					named[named.find(old_name)] = new_name


# ---------------------------------------------------------------- the roll --

## The groups right under this one, by id (not by name: a new name must not move anybody to another group).
static func under(all: Dictionary, group_id: String) -> Array[Archetype]:
	var out: Array[Archetype] = []
	for key in all.keys():
		if (all[key] as Archetype).parent == group_id:
			out.append(all[key])
	out.sort_custom(func(a: Archetype, b: Archetype) -> bool: return a.id < b.id)
	return out


## The group a roll of `group_id` with this number lands in: itself, or (and so on down) one of the groups under it.
## Null if there is no such group.
static func landed(all: Dictionary, group_id: String, number: int) -> Archetype:
	var at: Archetype = all.get(group_id)
	var seen := {}
	while at != null and not seen.has(at.id):
		seen[at.id] = true
		var odds: Array = []
		for below in under(all, at.id):
			odds.append([below, below.common])
		var next: Variant = _pick(odds, _rng(number, "group:" + at.id))
		if next == null:
			break                                          # none under it, or none of them ever chosen
		at = next
	return at


## The group and those above it, the topmost first.
static func line_of(all: Dictionary, group: Archetype) -> Array[Archetype]:
	var line: Array[Archetype] = []
	var at := group
	while at != null and not line.has(at):
		line.push_front(at)
		at = all.get(at.parent)
	return line


## What a group's people are for one aspect: [what it can be, the group that says so], from the nearest group in its
## line that says it; [null, null] if none does (everybody has what a new character has).
static func said(all: Dictionary, group: Archetype, aspect: String) -> Array:
	var line := line_of(all, group)
	for i in range(line.size() - 1, -1, -1):
		if line[i].people.has(aspect):
			return [line[i].people[aspect], line[i]]
	return [null, null]


## What an aspect can be, as the file keeps it (a range, or a list of choices and how common each is); null if it
## says nothing. What the editor puts in `people` goes through this.
static func cleaned_spec(aspect: String, raw: Variant) -> Variant:
	return _clean_spec(aspect, raw)


## The kit slots of a group's people, in the order they are filled, each with the group that says it (the roll
## fills them the same way: a slot of a group's own replaces the one of that name from above):
## [[the slot, whose it is], ...].
static func kit_said(all: Dictionary, group: Archetype) -> Array:
	var out: Array = []
	for a in line_of(all, group):
		for slot in a.kit:
			var found := -1
			for i in out.size():
				if String(((out[i] as Array)[0] as Dictionary)["slot"]) == String((slot as Dictionary)["slot"]):
					found = i
			if found < 0:
				out.append([slot, a])
			else:
				out[found] = [slot, a]
	return out


## The palettes a group's kit is narrowed to, and the group that says so: [the names, whose they are], or
## [[], null] where nobody narrows them.
static func palettes_said(all: Dictionary, group: Archetype) -> Array:
	var line := line_of(all, group)
	for i in range(line.size() - 1, -1, -1):
		if not line[i].palettes.is_empty():
			return [line[i].palettes, line[i]]
	return [[], null]


## The rules that hold for a group's people, each with the group that says it: [[the rule, whose it is], ...].
static func rules_said(all: Dictionary, group: Archetype) -> Array:
	var out: Array = []
	for a in line_of(all, group):
		for rule in a.rules:
			out.append([rule, a])
	return out


## A kit slot, or a rule, as a file's would be read: {} if it can do nothing.
static func cleaned_slot(raw: Variant) -> Dictionary:
	return _clean_slot(raw)


static func cleaned_rule(raw: Variant) -> Dictionary:
	return _clean_rule(raw)


## A person of this kind: a character of its own (id `group id`_`number`, named as the group it landed in), not
## added to the game file. The same number gives the same person. Null if there is no such group.
static func roll(all: Dictionary, group_id: String, number: int, game_file: GameFile) -> CharacterDef:
	var leaf := landed(all, group_id, number)
	if leaf == null:
		return null
	var says := {}
	var rule_list: Array = []
	var slots: Array = []
	var only: Array = []
	for a in line_of(all, leaf):
		says.merge(a.people, true)
		rule_list.append_array(a.rules)
		for slot in a.kit:
			var found := -1
			for i in slots.size():
				if String((slots[i] as Dictionary)["slot"]) == String((slot as Dictionary)["slot"]):
					found = i
			if found < 0:
				slots.append(slot)
			else:
				slots[found] = slot
		if not a.palettes.is_empty():
			only = a.palettes
	var c := CharacterDef.create("%s_%d" % [leaf.id, number], leaf.name)
	for aspect in ASPECTS:
		if c.body_child and CHILD_HAS_NO.has(aspect):
			continue                                         # a child has none, whatever a group or a rule says
		var spec: Variant = says.get(aspect)
		for rule in rule_list:
			var instead: Dictionary = (rule as Dictionary).get("is", {})
			if instead.has(aspect) and _holds((rule as Dictionary)["when"], c):
				spec = instead[aspect]
		if spec == null and aspect == GENITALS and not c.body_child:
			spec = GENITALS_UNSAID.duplicate(true)
		if spec is Array:
			spec = _thinned(spec, rule_list, c, aspect)
		if spec != null:
			_give(c, aspect, _rolled(spec, _rng(number, leaf.id + "/" + aspect)))
	for slot in slots:
		var place := String((slot as Dictionary)["at"])
		var rng := _rng(number, leaf.id + "/kit:" + String((slot as Dictionary)["slot"]))
		var pieces: Variant = _pick(_thinned((slot as Dictionary)["choices"], rule_list, c, ""), rng)
		if not pieces is Array:
			continue
		for piece in (pieces as Array):
			var item := game_file.item(String((piece as Dictionary)["item"])) if game_file != null else null
			if item == null:
				continue
			var palette := _palette(item, (piece as Dictionary).get("palettes", []), only, rng)
			if place == WORN:
				c.worn.append({"item": item.id, "palette": palette})
			else:
				c.set(String(PLACES[place][0]), item.id)
				c.set(String(PLACES[place][1]), palette)
	if game_file != null and HeldItemShape.two_handed(game_file.item(c.right_hand_id)):
		c.left_hand_id = ""                                # what takes both hands leaves the other with nothing
		c.left_hand_palette = ""
	return c.duplicate_as(c.id, c.name)                  # as a file's character is read: every number within its ends


## The kind a choice of genitals comes out as on a body type: "body" as the body type has, "other" as it has not,
## a kind as it is.
static func genitals_given(choice: String, body_type: int) -> String:
	var own := LowpolySkin.by_body_type(body_type)
	if choice == GENITALS_OTHER:
		return LowpolySkin.FEMININE if own == LowpolySkin.MASCULINE else LowpolySkin.MASCULINE
	return LowpolySkin.genitals_of(choice, body_type)


## A choice of genitals in words, as the Archetypes tab's chip says it.
static func genitals_words(choice: String) -> String:
	return "Other than body type" if choice == GENITALS_OTHER else LowpolySkin.genitals_words(choice)


## An aspect's choices, or (aspect "") a kit slot's, as the never and rare rules that hold for this person leave
## them: each choice a rule names is that many times as common (`times`; 0, never, if the rule gives none).
static func _thinned(odds: Array, rule_list: Array, c: CharacterDef, aspect: String) -> Array:
	var out: Array = []
	for o in odds:
		out.append([(o as Array)[0], float((o as Array)[1])])
	for r in rule_list:
		var rule: Dictionary = r
		var about_kit := aspect.is_empty() and rule.has("items")
		var about_aspect := not aspect.is_empty() and String(rule.get("aspect", "")) == aspect
		if not (about_kit or about_aspect) or not _holds(rule["when"], c):
			continue
		for o in out:
			var choice: Variant = (o as Array)[0]
			var named := false
			if about_kit:
				for piece in (choice as Array):
					named = named or (rule["items"] as Array).has((piece as Dictionary)["item"])
			elif rule.has("only"):
				named = not (rule["only"] as Array).has(choice)
			else:
				named = (rule.get("not", []) as Array).has(choice)
			if named:
				(o as Array)[1] *= float(rule.get("times", 0.0))
	return out


## The palette a piece is worn in: one of those the piece names (or, naming none, the item's), narrowed to the
## group's where it has any of them.
static func _palette(item: GarmentItem, named: Array, only: Array, rng: RandomNumberGenerator) -> String:
	var allowed: Array = []
	for p in (named if not named.is_empty() else item.palettes.keys()):
		if item.palettes.has(p):
			allowed.append(String(p))
	var narrowed: Array = allowed.filter(func(p: String) -> bool: return only.has(p))
	if not narrowed.is_empty():
		allowed = narrowed
	if allowed.is_empty():
		return ""
	return String(allowed[rng.randi_range(0, allowed.size() - 1)])


## What a spec comes out as: a number in its range, or one of its choices (itself a range, perhaps).
static func _rolled(spec: Variant, rng: RandomNumberGenerator) -> Variant:
	if spec is Dictionary:
		return rng.randi_range(int((spec as Dictionary)["from"]), int((spec as Dictionary)["to"]))
	if spec is Array:
		var chosen: Variant = _pick(spec, rng)
		return _rolled(chosen, rng) if chosen is Dictionary and (chosen as Dictionary).has("from") else chosen
	return spec


## One of [[choice, how common], ...]; null of none, or if none of them can be chosen.
static func _pick(odds: Array, rng: RandomNumberGenerator) -> Variant:
	var total := 0.0
	for o in odds:
		total += maxf(float((o as Array)[1]), 0.0)
	if total <= 0.0:
		return null
	var at := rng.randf() * total
	for o in odds:
		at -= maxf(float((o as Array)[1]), 0.0)
		if at < 0.0:
			return (o as Array)[0]
	return (odds[odds.size() - 1] as Array)[0]


## Give the character what an aspect came out as: a number, a yes or no, a stock hair style, a set of fields, or
## the field of its name. Hair and facial hair start from none, so a set says only what there is.
static func _give(c: CharacterDef, aspect: String, value: Variant) -> void:
	if value == null:
		return
	if NUMBERS.has(aspect):
		c.set(aspect, int(value))
	elif SWITCHES.has(aspect):
		c.set(aspect, bool(value))
	elif aspect == GENITALS:
		c.genitals = genitals_given(String(value), c.body_type)
	elif aspect == HAIR:
		c.set_hair(HairSettings.style_values(String(value)) if value is String else (value as Dictionary))
		if value is Dictionary and (value as Dictionary).get("hair_tie") is String:
			c.hair_tie = String((value as Dictionary)["hair_tie"])
	elif value is Dictionary:
		if aspect == FACIAL_HAIR:
			for part in FacialHairSettings.PARTS:
				c.set(part, FacialHairSettings.NONE)
			c.beard_hang = 0
		for key in (value as Dictionary).keys():
			c.set(String(key), (value as Dictionary)[key])
	else:
		c.set(aspect, String(value))


## Whether every `when` holds for the character so far: a range for a number, a list of the values it may have, or
## the one value. A field the character has not is never as wanted.
static func _holds(when: Dictionary, c: CharacterDef) -> bool:
	for key in when.keys():
		var value: Variant = c.get(String(key))
		var want: Variant = when[key]
		if value == null:
			return false
		if want is Dictionary:
			if not (value is int or value is float) or float(value) < float((want as Dictionary).get("from", -INF)) \
					or float(value) > float((want as Dictionary).get("to", INF)):
				return false
		elif want is Array:
			if not (want as Array).has(value):
				return false
		elif typeof(value) != typeof(want) or value != want:
			return false
	return true


## The dice for one thing about one person: from the number and the thing's name alone.
static func _rng(number: int, what: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:%s" % [number, what]).sha256_text().left(15).hex_to_int()   # well mixed: close numbers, far seeds
	return rng


# ---------------------------------------------------------------- cleaning --

static func _number(value: Variant, otherwise: float) -> float:
	return float(value) if (value is int or value is float) and is_finite(float(value)) else otherwise


static func _words(list: Array) -> Array:
	var out: Array = []
	for w in list:
		if w is String and not (w as String).is_empty() and not out.has(w):
			out.append(w)
	return out


## {aspect: spec}, the aspects there are and the specs that say something.
static func _clean_people(raw: Dictionary) -> Dictionary:
	var out := {}
	for aspect in ASPECTS:
		if raw.has(aspect):
			var spec: Variant = _clean_spec(aspect, raw[aspect])
			if spec != null:
				out[aspect] = spec
	return out


## A range (for a number), or a list of choices with how common each is; null if it is neither.
static func _clean_spec(aspect: String, raw: Variant) -> Variant:
	if raw is Dictionary:
		return _clean_range(raw) if NUMBERS.has(aspect) else null
	if not raw is Array:
		return null
	var out: Array = []
	for entry in (raw as Array):
		if not entry is Array or (entry as Array).size() < 2:
			continue
		var choice: Variant = _clean_choice(aspect, (entry as Array)[0])
		if choice != null:
			out.append([choice, JsonIO.normalize_numbers(maxf(_number((entry as Array)[1], 0.0), 0.0))])
	return out if not out.is_empty() else null


static func _clean_range(raw: Dictionary) -> Variant:
	if not (raw.get("from") is int or raw.get("from") is float) or not (raw.get("to") is int or raw.get("to") is float):
		return null
	var ends := [int(roundf(float(raw["from"]))), int(roundf(float(raw["to"])))]
	return {"from": mini(ends[0], ends[1]), "to": maxi(ends[0], ends[1])}


## A choice of the kind its aspect takes; null if it is not.
static func _clean_choice(aspect: String, raw: Variant) -> Variant:
	if NUMBERS.has(aspect):
		if raw is Dictionary:
			return _clean_range(raw)
		return int(roundf(float(raw))) if raw is int or raw is float else null
	if SWITCHES.has(aspect):
		return raw if raw is bool else null
	if raw is String:
		return raw if aspect != FACIAL_HAIR else null
	if raw is Dictionary:
		var out := {}
		for key in (raw as Dictionary).keys():
			var value: Variant = (raw as Dictionary)[key]
			if CharacterDef.FIELDS.has(String(key)) and String(key) != "name" and value is String:
				out[String(key)] = value
			elif NUMBER_FIELDS.has(String(key)) and (value is int or value is float):
				out[String(key)] = int(roundf(float(value)))
		return out
	return null


## A rule that can do something, or {}.
static func _clean_rule(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var out := {"when": {}}
	if (raw as Dictionary).get("when") is Dictionary:
		for key in ((raw as Dictionary)["when"] as Dictionary).keys():
			var want: Variant = JsonIO.normalize_numbers(raw["when"][key])
			if want is Dictionary:
				var ends := {}
				for end in ["from", "to"]:
					if (want as Dictionary).get(end) is int or (want as Dictionary).get(end) is float:
						ends[end] = want[end]
				want = ends
			if want is Dictionary or want is Array or want is String or want is bool or want is int or want is float:
				out["when"][String(key)] = want
	if (raw as Dictionary).get("is") is Dictionary:
		var instead := _clean_people(raw["is"])
		if not instead.is_empty():
			out["is"] = instead
			return out
	var times: Variant = JsonIO.normalize_numbers(rule_times(maxf(_number((raw as Dictionary).get("times"), 0.0), 0.0)))
	if (raw as Dictionary).get("items") is Array:
		var items := _words(raw["items"])
		if not items.is_empty():
			out["items"] = items
			if times is float or times != 0:
				out["times"] = times
			return out
	var aspect: Variant = (raw as Dictionary).get("aspect")
	if aspect is String and ASPECTS.has(aspect) and not NUMBERS.has(aspect):
		for kind in ["only", "not"]:
			if (raw as Dictionary).get(kind) is Array:
				var named: Array = []
				for choice in (raw[kind] as Array):
					var clean: Variant = _clean_choice(aspect, choice)
					if clean != null:
						named.append(clean)
				if kind == "only" or not named.is_empty():
					out["aspect"] = aspect
					out[kind] = named
					if times is float or times != 0:
						out["times"] = times
					return out
	return {}


## A rule's "times" as it is kept: the step's own value where it is one of RULE_TIMES written short (0.33 for a
## third), anything else as it is.
static func rule_times(times: float) -> float:
	for word in RULE_TIMES:
		if absf(times - float(RULE_TIMES[word])) < RULE_TIMES_NEAR:
			return float(RULE_TIMES[word])
	return times


## The editor's word for a rule's "times": "never" for none, or the nearest of RULE_TIMES.
static func rule_times_word(times: float) -> String:
	if times <= 0.0:
		return "never"
	var best := ""
	for word in RULE_TIMES:
		if best.is_empty() or absf(times - float(RULE_TIMES[word])) < absf(times - float(RULE_TIMES[best])):
			best = word
	return best


## A slot with a name, a place and its choices, or {}.
static func _clean_slot(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not (raw as Dictionary).get("slot") is String or String(raw["slot"]).is_empty():
		return {}
	var place: Variant = (raw as Dictionary).get("at", WORN)
	var out := {"slot": String(raw["slot"]), "at": place if place is String and PLACES.has(place) else WORN, "choices": []}
	if (raw as Dictionary).get("choices") is Array:
		for entry in (raw["choices"] as Array):
			if not entry is Array or (entry as Array).size() < 2 or not (entry as Array)[0] is Array:
				continue
			var pieces: Array = []
			for piece in ((entry as Array)[0] as Array):
				if piece is Dictionary and (piece as Dictionary).get("item") is String and not String(piece["item"]).is_empty():
					var one := {"item": String(piece["item"])}
					if (piece as Dictionary).get("palettes") is Array and not _words(piece["palettes"]).is_empty():
						one["palettes"] = _words(piece["palettes"])
					pieces.append(one)
			(out["choices"] as Array).append([pieces, JsonIO.normalize_numbers(maxf(_number((entry as Array)[1], 0.0), 0.0))])
	return out
