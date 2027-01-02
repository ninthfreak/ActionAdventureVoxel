@tool
class_name Catalog
extends RefCounted

## Everything that can be set about a person by a policy: one list, which the roll, the Archetypes tab, limits, targets and
## Claude's connection all ask (owner, 2026-12-31: "A system that catalogs/advertises parameters about an object would be
## ideal"; docs/SYMBOLS_AND_CATALOG.md). Something new is one entry here, and is then in all of them: never a list of these
## anywhere else.
##
## How each garment is worn is an entry for each garment ("open.uniform_jacket"; ClothWear.ASPECT): asked for by its id, and
## listed where a game is given (`ids`). They are rolled last, for what the person wears.
##
## An entry, in the order the things are rolled (a policy's target sees only what is before what it sets):
##
##   id         the character's field, and its name in a policy's "people"
##   name, is   what it is called, and what it is, in a line
##   page       where the Archetypes tab shows it: BODY, FACE or KIT
##   kind       NUMBER, SWITCH (yes or no), WORD, COLOR (a natural one or any of the 64), SET (always a set of fields)
##   low, high, step    a NUMBER's ends, and a condition's step
##   ends       a NUMBER chosen as ranges, not one by one: what its two ends are, in words
##   choices    func(game, library) -> [{"value", "label", "color", "symbol"}]: what it can be, asked each time, so that what was made a
##              moment ago is there. None for a NUMBER with ends
##   fields     a choice may be a set of these fields of the character
##   child      false: a child never has it
##   give       func(character, value, own hair styles, game): how a person gets it. None: it is the field's value
##   after_kit  true: settled once the person is dressed. Nothing can ask it, but limits count
##   on         func(character, game) -> the items it came out on. Empty: it does nothing for them
##   why_not    func(game, the items the people may wear) -> why it can do nothing for them, or ""
##   unsaid     what is so where no policy says, in words. None: as a new character has it
##   plain      func(character, own hair styles): what a new character has, as a choice. None: the field's value
##   describe   func(value, own hair styles): a set of fields in words
##   about      what Claude is told it is. None: what its reference says of the character's field, or `is`

const BODY := "Body"
const FACE := "Face & hair"
const KIT := "Kit"
const NUMBER := "number"
const SWITCH := "switch"
const WORD := "word"
const COLOR := "color"
const SET := "set"

const SCALE_WORDS: Array[String] = ["Smallest", "Smaller", "As made", "Larger", "Largest"]
## Facial hair to choose from: names for sets of the character's four lengths (and how far a beard hangs).
const FACIAL_STYLES := [
	["None", {}],
	["Stubble", {"mustache": "stubble", "sideburns": "stubble", "goatee": "stubble", "cheeks": "stubble"}],
	["Mustache", {"mustache": "medium"}],
	["Goatee", {"mustache": "short", "goatee": "short"}],
	["Sideburns", {"sideburns": "medium"}],
	["Short beard", {"mustache": "short", "sideburns": "short", "goatee": "short", "cheeks": "short"}],
	["Full beard", {"mustache": "medium", "sideburns": "medium", "goatee": "medium", "cheeks": "medium"}],
	["Long beard", {"mustache": "long", "sideburns": "long", "goatee": "long", "cheeks": "long", "beard_hang": 2}],
]

static var _entries: Array[Dictionary] = _all()


## The entries, in the order they are rolled. Not to be changed.
static func entries() -> Array[Dictionary]:
	return _entries


## With a game, how each of its garments that opens is worn too.
static func ids(game: GameFile = null) -> Array[String]:
	var out: Array[String] = []
	for e in _entries:
		out.append(e["id"])
	if game != null:
		for id in game.clothing_ids():
			if ClothWear.ever(game.item(id)):
				out.append(ClothWear.ASPECT + id)
	return out


static func has(id: String) -> bool:
	return place_of(id) >= 0


## An entry, {} if there is none.
static func entry(id: String) -> Dictionary:
	if not ClothWear.item_of(id).is_empty():
		return _open(ClothWear.item_of(id))
	var at := place_of(id)
	return _entries[at] if at >= 0 else {}


## Where in the order a thing is rolled; -1 if there is none.
static func place_of(id: String) -> int:
	if not ClothWear.item_of(id).is_empty():
		return _entries.size()
	for i in _entries.size():
		if _entries[i]["id"] == id:
			return i
	return -1


## Whether a thing is settled once the person is dressed.
static func after_kit(id: String) -> bool:
	return entry(id).get("after_kit", false)


static func is_number(id: String) -> bool:
	return entry(id).get("kind") == NUMBER


static func is_switch(id: String) -> bool:
	return entry(id).get("kind") == SWITCH


## What a thing can be: [{"value", "label", "color" (some)}].
static func choices(id: String, game: GameFile, library: LowpolyLibrary) -> Array:
	var e := entry(id)
	if e.get("kind") == SWITCH:
		return [{"value": false, "label": "No"}, {"value": true, "label": "Yes"}]
	return e["choices"].call(game, library) if e.has("choices") else []


## Give a person what a thing came out as. Null is as a new character has it.
static func give(c: CharacterDef, id: String, value: Variant, own: Dictionary = {}, game: GameFile = null) -> void:
	if value == null:
		return
	var e := entry(id)
	if e.has("give"):
		e["give"].call(c, value, own, game)
	elif e.get("kind") == NUMBER:
		c.set(id, int(value))
	elif e.get("kind") == SWITCH:
		c.set(id, bool(value))
	elif value is Dictionary:
		_give_fields(c, value)
	else:
		c.set(id, String(value))


static func _give_fields(c: CharacterDef, values: Dictionary) -> void:
	for key in values:
		c.set(String(key), values[key])


## What a new character has, as a choice.
static func plain(id: String, own: Dictionary) -> Variant:
	var c := CharacterDef.create("plain", "plain")
	var e := entry(id)
	return e["plain"].call(c, own) if e.has("plain") else c.get(id)


## Put in one more, rolled last, or take it out again: for the tests, which see that it is then everywhere.
static func add(e: Dictionary) -> void:
	_entries.append(e)


static func take_out(id: String) -> void:
	_entries.remove_at(place_of(id))


# ------------------------------------------------------------------ the entries --

static func _named(values: Array, words: Callable) -> Array:
	return values.map(func(v: Variant) -> Dictionary: return {"value": v, "label": words.call(v)})


static func _capital(word: String) -> String:
	return word.capitalize()


static func _all() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"id": "body_child", "page": BODY, "kind": SWITCH, "name": "Child", "is": "Whether a person is a child. A child gets no facial hair and no age lines."},
		{"id": "body_short", "page": BODY, "kind": SWITCH, "name": "Short", "is": "Whether a person has the short body."},
		{"id": "body_type", "page": BODY, "kind": NUMBER, "low": 0, "high": 100, "step": 10, "ends": ["Feminine", "Masculine"],
			"name": "Body type", "is": "From feminine (0) to masculine (100)."},
		{"id": "body_build", "page": BODY, "kind": NUMBER, "low": 0, "high": 100, "step": 10, "ends": ["Slim", "Heavy"],
			"name": "Build", "is": "From slim (0) to heavy (100)."},
		{"id": "scale", "page": BODY, "kind": NUMBER, "low": -LowpolyAssembler.SCALE_STEPS, "high": LowpolyAssembler.SCALE_STEPS, "step": 1,
			"name": "Scale", "is": "The whole person, 4% bigger or smaller a step.", "choices": _scales},
		{"id": "age_lines", "page": BODY, "kind": WORD, "child": false, "name": "Age lines", "is": "Lines on the face, more for each age.",
			"choices": func(_g: GameFile, _l: LowpolyLibrary) -> Array: return _named(LowpolyAge.AGES, LowpolyAge.words)},
		{"id": "muscle", "page": BODY, "kind": WORD, "name": "Muscle lines", "is": "A few lines on the bare skin of the body.",
			"choices": func(_g: GameFile, _l: LowpolyLibrary) -> Array: return _named(LowpolySkin.MUSCLE, LowpolySkin.words)},
		{"id": Archetype.GENITALS, "page": BODY, "kind": WORD, "name": "Genitals", "is": "A simple shape on the bare body, for the game to blur.",
			"about": "The simple shape at the front of the bare body, for the game to blur. 'body' is the same as the body type, 'other' the "
				+ "kind the body type has not; a rolled person holds a kind (masculine, feminine or none), and that is what a target's "
				+ "'when' asks. Where no policy says, people have [[\"body\", 19], [\"other\", 1]]: 19 in 20 the same as the body type. A child has none.",
			"choices": func(_g: GameFile, _l: LowpolyLibrary) -> Array: return _named(Archetype.GENITALS_CHOICES, Archetype.genitals_words),
			"give": func(c: CharacterDef, v: Variant, _own: Dictionary, _g: GameFile) -> void: c.genitals = Archetype.genitals_given(String(v), c.body_type)},
		{"id": "head_shape", "page": FACE, "kind": WORD, "name": "Head", "is": "The shape of the head.",
			"choices": func(_g: GameFile, l: LowpolyLibrary) -> Array: return _named(l.head_shapes() if l != null else [], _capital)},
		{"id": "ears", "page": FACE, "kind": WORD, "name": "Ears", "is": "The ears.",
			"choices": func(_g: GameFile, l: LowpolyLibrary) -> Array: return _named(l.ear_kinds() if l != null else ["usual"], LowpolyLibrary.ear_words)},
		{"id": "skin_tone", "page": FACE, "kind": COLOR, "name": "Skin", "is": "The skin tone.",
			"choices": func(_g: GameFile, _l: LowpolyLibrary) -> Array: return _colored(GameColors.SKIN_TONE_NAMES, func(n: String) -> Color: return GameColors.skin_tones(n)[1])},
		{"id": "hair_color", "page": FACE, "kind": COLOR, "name": "Hair color", "is": "The color of the hair, the brows and any beard.",
			"choices": func(_g: GameFile, _l: LowpolyLibrary) -> Array: return _colored(GameColors.HAIR_COLOR_NAMES, func(n: String) -> Color: return GameColors.hair_color(n))},
		{"id": "eye_color", "page": FACE, "kind": COLOR, "name": "Eye color", "is": "The color of the eyes.",
			"choices": func(_g: GameFile, _l: LowpolyLibrary) -> Array: return _colored(GameColors.EYE_COLOR_NAMES, func(n: String) -> Color: return GameColors.eye_color(n))},
		{"id": "eye_size", "page": FACE, "kind": NUMBER, "low": LowpolyFace.EYE_STEPS[0], "high": LowpolyFace.EYE_STEPS[1], "step": 1,
			"name": "Eye size", "is": "The eyes 10% smaller or larger.", "choices": _eye_sizes},
		{"id": "long_lashes", "page": FACE, "kind": SWITCH, "name": "Long lashes", "is": "Whether a person has long eyelashes."},
		{"id": Archetype.HAIR, "page": FACE, "kind": WORD, "name": "Hair",
			"is": "The hair style. Any short, Any fancy and the like stand for every style of that kind.",
			"about": "The hair: a style by name, its values as a set, or every style of a kind ('any:long', 'any:fancy'), which share how common it "
				+ "is. A limit or a target can name a kind too. A style's length is worked out; its tags are ticked on the Character tab.",
			"fields": Array(HairSettings.KEYS) + ["hair_tie"], "choices": _hair, "give": _give_hair, "plain": _plain_hair,
			"describe": func(v: Dictionary, own: Dictionary) -> String: return HairSettings.describe(v, own)},
		{"id": Archetype.FACIAL_HAIR, "page": FACE, "kind": SET, "child": false, "name": "Facial hair", "is": "Mustache and beard.",
			"about": "Facial hair: always a set of the character's values, starting from none. {} is none.",
			"fields": Array(FacialHairSettings.PARTS) + ["mustache_shape", "beard_hang", "beard_tip"],
			"choices": func(_g: GameFile, _l: LowpolyLibrary) -> Array: return FACIAL_STYLES.map(func(s: Array) -> Dictionary: return {"value": s[1], "label": s[0]}),
			"give": _give_facial, "plain": func(_c: CharacterDef, _own: Dictionary) -> Variant: return {},
			"describe": func(v: Dictionary, _own: Dictionary) -> String: return FacialHairSettings.describe(v)},
		{"id": "glasses", "page": FACE, "kind": WORD, "name": "Glasses", "is": "Glasses, and their frame's shape.",
			"fields": ["glasses", "glasses_thickness", "glasses_lenses", "glasses_frame", "glasses_lens"],
			"choices": func(_g: GameFile, _l: LowpolyLibrary) -> Array: return _named(GlassesSettings.STYLES, GlassesSettings.label)},
		{"id": "mask", "page": FACE, "kind": WORD, "name": "Mask", "is": "A mask over the face.",
			"fields": ["mask", "mask_texture", "mask_color", "mask_palette"],
			"choices": func(_g: GameFile, _l: LowpolyLibrary) -> Array: return _named(MaskSettings.STYLES, MaskSettings.label)},
		{"id": "lids", "page": FACE, "kind": WORD, "name": "Eyelids", "is": "The eyelids a person has at rest.",
			"choices": func(_g: GameFile, _l: LowpolyLibrary) -> Array: return _named(EyeLids.names(), EyeLids.display_name)},
		{"id": "mouth", "page": FACE, "kind": WORD, "name": "Mouth", "is": "The mouth a person has at rest.",
			"choices": func(_g: GameFile, _l: LowpolyLibrary) -> Array: return _named(Mouths.names(), Mouths.display_name)},
	]
	for place in ClothSymbols.PLACES:
		out.append(_symbol(place))
	return out


## How one garment is worn, closed or open: an entry for each garment there is, made when it is asked for.
static func _open(item_id: String) -> Dictionary:
	return {"id": ClothWear.ASPECT + item_id, "page": KIT, "kind": WORD, "after_kit": true, "name": item_id,
		"is": "How this one garment is worn: closed, open so far, or unzipped; a helmet, its visor up or down. It says nothing of anything else they wear.",
		"choices": func(g: GameFile, _l: LowpolyLibrary) -> Array: return _named(ClothWear.ways_of(g.item(item_id) if g != null else null),
			func(way: String) -> String: return ClothWear.WORDS[ClothWear.clean(way)]),
		"plain": func(_c: CharacterDef, _own: Dictionary) -> Variant: return ClothWear.AS_MADE_CHOICE,
		"unsaid": "no policy sets it: a saved outfit keeps its own, and the rest is as made.",
		"give": func(c: CharacterDef, v: Variant, _own: Dictionary, _g: GameFile) -> void: ClothWear.give(c, item_id, String(v)),
		"why_not": func(g: GameFile, items: Array) -> String:
			if not ClothWear.ever(g.item(item_id)):
				return "It has no zip or buttons over the chest to open, and no visor. Clothes tab, Item page, Front; a helmet, Items tab, Fit page."
			return "" if items.has(item_id) else "Nothing in this archetype's kit puts it on."}


## A symbol on what somebody wears, in one of its places (ClothSymbols): the garments say whether they have it.
static func _symbol(place: String) -> Dictionary:
	var words: String = ClothSymbols.WORDS[place]
	return {"id": ClothSymbols.ASPECT + place, "page": KIT, "kind": WORD, "after_kit": true, "name": words + " symbol",
		"is": "The symbol on the %s of whatever they wear that has a place for one, in its palette's color." % words.to_lower(),
		"about": ("The symbol on the %s of whatever they wear that has that place (an item's 'symbols'), in the color its palette gives the role "
			+ "'symbol': the static sign's icons. 'none' takes off one an outfit came with. Settled last, after the kit, so a target can ask "
			+ "what is held; no target can ask about the symbol itself.") % words.to_lower(),
		"choices": _symbols, "plain": func(_c: CharacterDef, _own: Dictionary) -> Variant: return ClothSymbols.NONE,
		"unsaid": "no policy sets it: a saved outfit keeps its own, and the rest has none.",
		"give": func(c: CharacterDef, v: Variant, _own: Dictionary, g: GameFile) -> void: ClothSymbols.give(g, c, place, String(v)),
		"on": func(c: CharacterDef, g: GameFile) -> Array: return ClothSymbols.worn_with(g, c, place).map(func(e: Dictionary) -> String: return e["item"]),
		"why_not": func(g: GameFile, items: Array) -> String:
			if items.any(func(id: String) -> bool: return g.item(id) != null and g.item(id).symbol_places.has(place)):
				return ""
			return "Nothing in this archetype's kit has a place for it. Tick \"%s\" on a garment: Clothes tab, Item page." % words}


static func _symbols(game: GameFile, _library: LowpolyLibrary) -> Array:
	var icons: Array = game.sign_icons.keys() if game != null else []
	icons.erase(ClothSymbols.NONE)
	icons.sort()
	return [{"value": ClothSymbols.NONE, "label": "None"}] + icons.map(func(id: String) -> Dictionary: return {"value": id, "label": id, "symbol": id})


static func _colored(names: Array, color_of: Callable) -> Array:
	return names.map(func(n: String) -> Dictionary: return {"value": n, "label": n.capitalize(), "color": color_of.call(n)})


static func _scales(_game: GameFile, _library: LowpolyLibrary) -> Array:
	return _named(range(-LowpolyAssembler.SCALE_STEPS, LowpolyAssembler.SCALE_STEPS + 1), func(v: int) -> String: return SCALE_WORDS[clampi(v + 2, 0, 4)])


static func _eye_sizes(_game: GameFile, _library: LowpolyLibrary) -> Array:
	return _named(range(LowpolyFace.EYE_STEPS[0], LowpolyFace.EYE_STEPS[1] + 1), func(v: int) -> String: return LowpolyFace.size_words(v).get_slice(" (", 0))


static func _hair(game: GameFile, _library: LowpolyLibrary) -> Array:
	return _named(HairSettings.any_choices(), HairSettings.any_words) + _named(HairSettings.style_names(game.hair_styles if game != null else {}), str)


static func _give_hair(c: CharacterDef, value: Variant, own: Dictionary, _game: GameFile) -> void:
	c.set_hair(HairSettings.style_values(String(value), own) if value is String else (value as Dictionary))
	if value is Dictionary and value.get("hair_tie") is String:
		c.hair_tie = String(value["hair_tie"])


static func _plain_hair(c: CharacterDef, own: Dictionary) -> Variant:
	var style := HairSettings.style_of(c.hair_chosen(), own)
	return style if not style.is_empty() else c.hair_chosen()


## Facial hair starts from none, so a set says only what there is.
static func _give_facial(c: CharacterDef, value: Variant, _own: Dictionary, _game: GameFile) -> void:
	for part in FacialHairSettings.PARTS:
		c.set(part, FacialHairSettings.NONE)
	c.beard_hang = 0
	_give_fields(c, value)
