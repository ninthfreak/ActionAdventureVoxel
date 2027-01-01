@tool
class_name CharacterPolicy
extends RefCounted

## A policy: one thing that is so of some people (owner, 2026-12-31, a sysadmin: "something almost like Group Policy
## objects in Active Directory"; SPEC.md section 7.8). It has a target and sets one thing or many. An archetype is an
## ordered list of links to policies (GameFile.archetypes); a policy is kept once and may be linked in several. What a list
## makes of a person is PersonRoll's.
##
##   target    {"facts": {"job": ["miner", "guard"]}, "when": {"body_type": {"from": 51}}}: everything named must hold.
##             facts are the person's (PersonRoll); `when` asks what was rolled, as an archetype's rule does, and also
##             "hair": ["any:long"]. A target sees only what is settled before the thing the policy sets: facts, then
##             Catalog's in order, then the kit, then the symbols on what is worn. For anything earlier the policy is not in force.
##   people    {aspect: what it can be}, as an archetype's
##   kit       slots, as an archetype's; a piece is {"item", "palettes"} or a saved outfit, {"outfit": name}. No pieces is
##             nothing: that is said, where a slot left out falls through to the next policy
##   palettes  names: a piece that has one is worn in it ("North"). A piece that names its own palettes keeps to those
##   versions  the same of garments' versions (GarmentItem.versions): "buttons"
##   mix       {fact: [[value, how common], ...]}: the facts the game did not give
##   limits    choices made less common, whichever policy sets them: {"aspect", "not" or "only", "times"} or {"items",
##             "times"} (Archetype.RULE_TIMES; no times is never). These do not compete: every one in force counts

## A new game's: a villager, in the starter clothes, made of policies that another archetype can link too. How common a
## choice is, is one of the editor's five steps (HowCommon: 1 rare, 2 less, 4 usual, 8 more, 16 most).
const STARTER_ARCHETYPES := {"villager": {"name": "Villager", "links": [{"policy": "old_gray"}, {"policy": "old_men"}, {"policy": "lashes"},
	{"policy": "no_beards"}, {"policy": "no_skirts"}, {"policy": "women_hair"}, {"policy": "men_hair"}, {"policy": "villagers"}, {"policy": "everyone"}]}}
const STARTERS := {
	"old_gray": {"name": "Gray hair when old", "target": {"when": {"age_lines": ["senior", "elderly"]}},
		"people": {"hair_color": [["gray", 4], ["white", 4], ["dark brown", 1]]}},
	"old_men": {"name": "Thin hair on old men", "target": {"when": {"age_lines": ["elderly"], "body_type": {"from": 60, "to": 100}}},
		"people": {"hair": [["Balding", 4], ["Bald", 1], ["Short back and sides", 2]]}},
	"lashes": {"name": "Long lashes on women", "target": {"when": {"body_type": {"from": 0, "to": 40}}},
		"people": {"long_lashes": [[true, 4], [false, 4]]}},
	"no_beards": {"name": "No beards on women", "target": {"when": {"body_type": {"from": 0, "to": 50}}},
		"limits": [{"aspect": "facial_hair", "only": [{}]}]},
	"no_skirts": {"name": "No skirts on men", "target": {"when": {"body_type": {"from": 51, "to": 100}}},
		"limits": [{"items": ["skirt", "bodice"]}]},
	"women_hair": {"name": "Women's hair", "target": {"when": {"body_type": {"from": 0, "to": 40}}},
		"limits": [{"aspect": "hair", "times": 0.1, "not": ["any:masculine"]}]},
	"men_hair": {"name": "Men's hair", "target": {"when": {"body_type": {"from": 60, "to": 100}}},
		"limits": [{"aspect": "hair", "times": 0.1, "not": ["any:feminine"]}]},
	"villagers": {"name": "Villager clothes",
		"people": {"facial_hair": [[{}, 8],
			[{"mustache": "stubble", "sideburns": "stubble", "goatee": "stubble", "cheeks": "stubble"}, 2],
			[{"mustache": "short", "sideburns": "short", "goatee": "short", "cheeks": "short"}, 2],
			[{"mustache": "medium"}, 1]]},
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
			{"slot": "cloak", "choices": [[[], 8], [[{"item": "cloak"}], 1]]}]},
	"everyone": {"name": "Everyone", "people": {
		"body_short": [[false, 16], [true, 1]],
		"body_type": [[{"from": 0, "to": 100}, 4]],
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
			["Curtains", 1], ["Pixie", 1], ["Bob, parted", 1], ["Long with bangs", 1], ["Long, swept back", 1],
			["Bob with bangs", 2], ["Shoulder length", 2], ["Long, parted", 2], ["Ponytail", 2], ["Bun", 1]],
		"glasses": [["none", 16], ["round", 1], ["square", 1]]}},
}

var id := ""
var name := ""
var target := {"facts": {}, "when": {}}
var people: Dictionary = {}
var kit: Array = []
var palettes: Array = []
var versions: Array = []
var mix: Dictionary = {}
var limits: Array = []


static func from_json(p_id: String, data: Dictionary) -> CharacterPolicy:
	var p := CharacterPolicy.new()
	p.id = p_id
	p.name = String(data["name"]) if data.get("name") is String and not String(data["name"]).is_empty() else p_id
	var raw_target: Dictionary = data["target"] if data.get("target") is Dictionary else {}
	if raw_target.get("facts") is Dictionary:
		for kind in raw_target["facts"]:
			if raw_target["facts"][kind] is Array:
				p.target["facts"][String(kind)] = Archetype._words(raw_target["facts"][kind])
	# a rule's reader does the rest: it knows a `when`, and every kind of limit
	p.target["when"] = Archetype._clean_rule({"when": raw_target.get("when", {}), "items": ["any"]})["when"]
	if data.get("people") is Dictionary:
		p.people = Archetype._clean_people(data["people"])
	if data.get("kit") is Array:
		var seen := {}
		for raw in data["kit"]:
			var slot := _clean_slot(raw)
			if not slot.is_empty() and not seen.has(slot["slot"]):
				seen[slot["slot"]] = true
				p.kit.append(slot)
	if data.get("palettes") is Array:
		p.palettes = Archetype._words(data["palettes"])
	if data.get("versions") is Array:
		p.versions = Archetype._words(data["versions"])
	if data.get("mix") is Dictionary:
		for kind in data["mix"]:
			var odds := _clean_odds(data["mix"][kind])
			if not odds.is_empty():
				p.mix[String(kind)] = odds
	if data.get("limits") is Array:
		for raw in data["limits"]:
			if raw is Dictionary and not raw.has("is"):
				var limit := Archetype._clean_rule(raw)
				if not limit.is_empty():
					limit.erase("when")
					p.limits.append(limit)
	return p


func to_json() -> Dictionary:
	var out := {"name": name}
	var aims := {}
	for part in target:
		if not (target[part] as Dictionary).is_empty():
			aims[part] = (target[part] as Dictionary).duplicate(true)
	for entry in [["target", aims], ["people", people], ["kit", kit], ["palettes", palettes], ["versions", versions], ["mix", mix], ["limits", limits]]:
		if not entry[1].is_empty():
			out[entry[0]] = entry[1].duplicate(true)
	return out


func duplicate_as(p_id: String, p_name: String) -> CharacterPolicy:
	var p := CharacterPolicy.from_json(p_id, to_json())
	p.name = p_name
	return p


static func all_from_json(data: Dictionary) -> Dictionary:
	var out := {}
	for key in data:
		if data[key] is Dictionary:
			out[String(key)] = from_json(String(key), data[key])
	return out


static func _clean_odds(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for entry in raw:
			if entry is Array and entry.size() >= 2 and entry[0] is String:
				out.append([entry[0], JsonIO.normalize_numbers(maxf(Archetype._number(entry[1], 0.0), 0.0))])
	return out


## A slot as an archetype's, whose pieces may be outfits too.
static func _clean_slot(raw: Variant) -> Dictionary:
	var out := Archetype._clean_slot(raw)
	if out.is_empty() or not raw.get("choices") is Array:
		return out
	out["choices"] = []
	for entry in raw["choices"]:
		if not entry is Array or entry.size() < 2 or not entry[0] is Array:
			continue
		var pieces: Array = []
		for piece in entry[0]:
			if piece is Dictionary and piece.get("outfit") is String and not String(piece["outfit"]).is_empty():
				pieces.append({"outfit": piece["outfit"]})
			else:                                            # one piece, as an archetype's slot reads it
				var read := Archetype._clean_slot({"slot": "one", "choices": [[[piece], 1]]})
				pieces.append_array(read["choices"][0][0])
		out["choices"].append([pieces, JsonIO.normalize_numbers(maxf(Archetype._number(entry[1], 0.0), 0.0))])
	return out


# ------------------------------------------------- what was deleted or renamed --

func drop_item(item_id: String) -> void:
	_as_archetype(func(a: Archetype) -> void: a.drop_item(item_id))


func rename_palette(item_id: String, old_name: String, new_name: String) -> void:
	_as_archetype(func(a: Archetype) -> void: a.rename_palette(item_id, old_name, new_name))


func drop_hair_style(style: String) -> void:
	_as_archetype(func(a: Archetype) -> void: a.drop_hair_style(style))


func drop_symbol(icon: String) -> void:
	_as_archetype(func(a: Archetype) -> void:
		for place in ClothSymbols.PLACES:
			a.drop_choice(ClothSymbols.ASPECT + place, icon))


## An outfit deleted: the pieces that were it are nothing.
func drop_outfit(outfit: String) -> void:
	for slot in kit:
		for choice in slot["choices"]:
			choice[0] = (choice[0] as Array).filter(func(piece: Dictionary) -> bool: return String(piece.get("outfit", "")) != outfit)


## An archetype follows these already, in lists of the same form: the policy's own are handed to one (its outfits aside).
func _as_archetype(change: Callable) -> void:
	var a := Archetype.new()
	a.people = people
	a.rules = limits
	for slot in kit:
		var items := {"slot": slot["slot"], "choices": []}
		for choice in slot["choices"]:
			items["choices"].append([(choice[0] as Array).filter(func(piece: Dictionary) -> bool: return piece.has("item")), choice[1]])
		a.kit.append(items)
	change.call(a)
	for i in kit.size():
		for j in kit[i]["choices"].size():
			var was: Array = kit[i]["choices"][j][0]
			kit[i]["choices"][j][0] = was.filter(func(piece: Dictionary) -> bool:
				return piece.has("outfit") or a.kit[i]["choices"][j][0].has(piece))
