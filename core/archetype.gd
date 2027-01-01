@tool
class_name Archetype
extends RefCounted

## The lists a person is rolled from, and how they are read: what each aspect of a person can be, kit slots, and the choices
## made less common. A policy is made of these (CharacterPolicy), and PersonRoll rolls from them; both use this.
##
## It is also an archetype as files before version 62 held one: a group under a group, with rules. Such a file is read
## here and made into policies as it opens (PersonRoll.from_archetypes). Nothing makes one any more.
##
## People. For each aspect of a person (Catalog, in the order they are rolled), what it can be:
##     {"from": 60, "to": 100}        a number anywhere from one end to the other
##     [["pale", 3], ["tan", 1]]      one of these, each as common as its number
## A choice is a value of the character's field of that name (a number, where it can also be a range;
## yes or no; otherwise a word), or a set of the character's fields ({"mustache": "short"}; {} is no
## facial hair, which is always a set). A hair choice is a style's name, the hair's values as a set, or every style of
## a kind ("any:long", "any:fancy": HairSettings.ANY), which share how common it is; a limit may name a kind too. An
## aspect nobody names keeps the value a new character has; but genitals, which are then the same as the body type
## 19 times in 20 and the other kind the 20th (GENITALS_UNSAID).
##
## Kit. Slots: a name, where it goes (`at`: worn, or a hand, a hip, the back) and its choices, each a list of pieces
## ({"item": id, "palettes": [names]}) and how common; no pieces is nothing.
##
## Less common (owner: "prevent things like full beards on feminine bodies, or at least make them rare"):
##     "aspect": name, "not": [choices]     these choices of the aspect are never chosen, or with "times" less
##                                          often (RULE_TIMES: 0.1, a tenth as often, is rare)
##     "aspect": name, "only": [choices]    the same for every choice but these (no facial hair but none)
##     "items": [ids]                       the same for every kit choice with one of these items
## (Not a check after the roll: that can only throw a person away and roll again, which cannot say "rare" and shifts
## everything else the roll decided.)
##
## It makes no shape, so it has no twin in lowpoly/ (as the scale has none).

const HAIR := "hair"
const FACIAL_HAIR := "facial_hair"
## How often the choices a rule names still happen, by the editor's word for it: rare a tenth as often, uncommon a
## third, less common two thirds (owner, 2026-12, of never and rare: "I'd like to add both "less common" and
## "uncommon" to that list"; and "2/3 and 1/3 are better than 1/2 and 1/4"). Never is no "times" at all. A file
## may hold any number: one written short (0.33) is read as its step, and the editor shows any other as the nearest.
const RULE_TIMES := {"rare": 0.1, "uncommon": 1.0 / 3.0, "less": 2.0 / 3.0}
const RULE_TIMES_NEAR := 0.01        ## a "times" this near a step is that step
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


## Whether two archetypes are the same, the id aside.
func same_as(other: Archetype) -> bool:
	return other != null and to_json() == other.to_json()


## An item was deleted from the game file: no piece and no rule names it any more. A choice that was only that item
## is nothing now.
func drop_item(item_id: String) -> void:
	people.erase(ClothWear.ASPECT + item_id)
	rules.assign(rules.filter(func(rule: Dictionary) -> bool: return rule.get("aspect", "") != ClothWear.ASPECT + item_id))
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


## A hair style was deleted from the game file: no list and no rule names it any more.
func drop_hair_style(style: String) -> void:
	drop_choice(HAIR, style)


## The same for any aspect whose choices are words: a hair style, a symbol.
func drop_choice(aspect: String, word: String) -> void:
	_drop_word(people, aspect, word)
	for i in range(rules.size() - 1, -1, -1):
		var rule: Dictionary = rules[i]
		if rule.has("is"):
			_drop_word(rule["is"], aspect, word)
			if (rule["is"] as Dictionary).is_empty():
				rules.remove_at(i)
		elif String(rule.get("aspect", "")) == aspect:
			var named: Array = rule["only"] if rule.has("only") else rule["not"]
			if named.has(word):
				named.erase(word)
				if named.is_empty():                       # "only" of nothing would leave nothing to choose
					rules.remove_at(i)


static func _drop_word(said_: Dictionary, aspect: String, word: String) -> void:
	if not said_.get(aspect) is Array:
		return
	said_[aspect] = (said_[aspect] as Array).filter(func(entry: Array) -> bool: return not entry[0] is String or entry[0] != word)
	if (said_[aspect] as Array).is_empty():
		said_.erase(aspect)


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


## The group and those above it, the topmost first.
static func line_of(all: Dictionary, group: Archetype) -> Array[Archetype]:
	var line: Array[Archetype] = []
	var at := group
	while at != null and not line.has(at):
		line.push_front(at)
		at = all.get(at.parent)
	return line


## What an aspect can be, as the file keeps it (a range, or a list of choices and how common each is); null if it
## says nothing. What the editor puts in `people` goes through this.
static func cleaned_spec(aspect: String, raw: Variant) -> Variant:
	return _clean_spec(aspect, raw)


static func cleaned_rule(raw: Variant) -> Dictionary:
	return _clean_rule(raw)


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
static func _thinned(odds: Array, rule_list: Array, c: CharacterDef, aspect: String, own: Dictionary = {}) -> Array:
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
				named = not _is_named(rule["only"], choice, aspect, own)
			else:
				named = _is_named(rule.get("not", []), choice, aspect, own)
			if named:
				(o as Array)[1] *= float(rule.get("times", 0.0))
	return out


## Whether a rule's choices name this one: itself, or (of hair) a kind it is of.
static func _is_named(named: Array, choice: Variant, aspect: String, own: Dictionary) -> bool:
	if named.has(choice):
		return true
	if aspect != HAIR or not named.any(HairSettings.is_any):
		return false
	return HairSettings.kinds_of(choice, own).any(func(kind: String) -> bool: return named.has(HairSettings.ANY + kind))


## A hair list with each "any" choice as the styles it stands for, sharing how common it is. A style named twice, by
## itself and by its kind, is as common as both. A style there is none of is left out.
static func each_style(odds: Array, own: Dictionary) -> Array:
	var out: Array = []
	var at := {}
	for o in odds:
		var choice: Variant = (o as Array)[0]
		if not choice is String:
			out.append(o)
			continue
		var names: Array = HairSettings.styles_of(choice, own) if HairSettings.is_any(choice) else \
			([] if HairSettings.style_values(choice, own).is_empty() else [choice])
		for name in names:
			var share := float((o as Array)[1]) / names.size()
			if at.has(name):
				(at[name] as Array)[1] += share
			else:
				at[name] = [name, share]
				out.append(at[name])
	return out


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
	var each: Array = raw.keys().filter(func(key: Variant) -> bool: return key is String and not ClothWear.item_of(key).is_empty())
	each.sort()
	for aspect: String in Catalog.ids() + each:
		if raw.has(aspect):
			var spec: Variant = _clean_spec(aspect, raw[aspect])
			if spec != null:
				out[aspect] = spec
	return out


## A range (for a number), or a list of choices with how common each is; null if it is neither.
static func _clean_spec(aspect: String, raw: Variant) -> Variant:
	if raw is Dictionary:
		return _clean_range(raw) if Catalog.is_number(aspect) else null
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
	if Catalog.is_number(aspect):
		if raw is Dictionary:
			return _clean_range(raw)
		return int(roundf(float(raw))) if raw is int or raw is float else null
	if Catalog.is_switch(aspect):
		return raw if raw is bool else null
	if raw is String:
		return raw if Catalog.entry(aspect)["kind"] != Catalog.SET else null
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
	if aspect is String and Catalog.has(aspect) and not Catalog.is_number(aspect):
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
