@tool
class_name PersonRoll
extends RefCounted

## A person from an archetype made of policies (CharacterPolicy; SPEC.md section 7.8), and why they came out so.
##
## Facts are what the game knows of a person before they are drawn: a job, a region, a city. The owner makes the kinds
## (GameFile.facts), in order:
##     [{"id": "region", "name": "Region", "values": [{"id": "north", "name": "North", "common": 4}]},
##      {"id": "city", "name": "City", "in": "region", "values": [{"id": "frostport", "name": "Frostport", "in": "north"}]}]
## A kind may be "in" one before it, each value in one of that one's: a city given gives its region.
##
## An archetype (GameFile.archetypes) is {"name", "links": [{"policy": id, "off": true}]}, the top of the list first. Each thing about a person
## is settled on its own, in order (facts, Catalog, kit slots, what goes on what is worn): of the policies in force that say it, the one
## nearest the top wins. What none says is as a new character has it.
##
## Each thing is rolled from the person's number and its own name alone, not from the archetype: who changes their job
## keeps their face. So two people of one number are alike, whatever they are rolled as: the game gives each its own.
##
## It makes no shape, so it has no twin in lowpoly/.

## The kinds of fact a game starts with, none with a value yet. Region before job, so that a region can have a mix of jobs.
const STARTER_FACTS := [{"id": "region", "name": "Region", "values": []}, {"id": "city", "name": "City", "in": "region", "values": []},
	{"id": "job", "name": "Job", "values": []}]
const KIT := 1000                    ## the kit's place in the order things are settled: after every aspect but those on what is worn
const NEVER := 3000                  ## and the place of what never is


# ------------------------------------------------------------------ facts --

static func clean_facts(raw: Variant) -> Array:
	var out: Array = []
	var seen := {}                       # kind -> its values' ids
	if not raw is Array:
		return out
	for entry in raw:
		if not entry is Dictionary or not entry.get("id") is String or String(entry["id"]).is_empty() or seen.has(entry["id"]):
			continue
		var kind := {"id": String(entry["id"]), "name": _name(entry), "values": []}
		var above := String(entry["in"]) if entry.get("in") is String else ""
		if seen.has(above):
			kind["in"] = above
		var ids := {}
		for value in (entry["values"] if entry.get("values") is Array else []):
			if not value is Dictionary or not value.get("id") is String or String(value["id"]).is_empty() or ids.has(value["id"]):
				continue
			var one := {"id": String(value["id"]), "name": _name(value),
				"common": JsonIO.normalize_numbers(maxf(Archetype._number(value.get("common"), 4.0), 0.0))}
			if kind.has("in"):
				if not value.get("in") is String or not seen[above].has(value["in"]):
					continue                                 # a city in no region there is
				one["in"] = value["in"]
			ids[one["id"]] = true
			kind["values"].append(one)
		seen[kind["id"]] = ids
		out.append(kind)
	return out


static func _name(entry: Dictionary) -> String:
	return String(entry["name"]) if entry.get("name") is String and not String(entry["name"]).is_empty() else String(entry["id"])


## The ids of a kind's values: [] if there is no such kind.
static func values_of(kinds: Array, id: String) -> Array:
	for kind in kinds:
		if kind["id"] == id:
			return (kind["values"] as Array).map(func(v: Dictionary) -> String: return v["id"])
	return []


static func _value(kind: Dictionary, id: String) -> Dictionary:
	for value in kind["values"]:
		if value["id"] == id:
			return value
	return {}


## What is wrong with the facts the game gives: [] if nothing.
static func wrong_facts(kinds: Array, given: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var known := {}
	for kind in kinds:
		known[kind["id"]] = kind
	for key in given:
		if not known.has(key):
			out.append("there is no fact '%s'" % key)
		elif _value(known[key], String(given[key])).is_empty():
			out.append("there is no %s '%s'" % [key, given[key]])
	for kind in kinds:
		if kind.has("in") and given.has(kind["id"]) and given.has(kind["in"]):
			var value := _value(kind, String(given[kind["id"]]))
			if not value.is_empty() and value["in"] != given[kind["in"]]:
				out.append("%s '%s' is in %s '%s', not '%s'" % [kind["id"], value["id"], kind["in"], value["in"], given[kind["in"]]])
	return out


## The facts as given, those that are none left out, and what each is in (a city's region, whatever region was given).
static func _given(kinds: Array, given: Dictionary) -> Dictionary:
	var out := {}
	for i in range(kinds.size() - 1, -1, -1):
		var kind: Dictionary = kinds[i]
		var value := _value(kind, String(out.get(kind["id"], given.get(kind["id"], ""))))
		if not value.is_empty():
			out[kind["id"]] = value["id"]
			if kind.has("in"):
				out[kind["in"]] = value["in"]
	return out


# --------------------------------------------------------------- archetypes --

static func clean_archetypes(data: Dictionary) -> Dictionary:
	var out := {}
	for key in data:
		if not data[key] is Dictionary:
			continue
		var links: Array = []
		var seen := {}
		for raw in (data[key]["links"] if data[key].get("links") is Array else []):
			if raw is Dictionary and raw.get("policy") is String and not seen.has(raw["policy"]):
				seen[raw["policy"]] = true
				links.append({"policy": raw["policy"], "off": true} if raw.get("off") is bool and raw["off"] else {"policy": raw["policy"]})
		out[String(key)] = {"name": _name({"id": String(key), "name": data[key].get("name")}), "links": links}
	return out


# ----------------------------------------------------------------- the roll --

## Where a thing stands in the order it is settled in; past everything for what is never settled.
static func place_of(key: String) -> int:
	if Catalog.has(key):
		return Catalog.place_of(key) + (KIT + 1 if Catalog.after_kit(key) else 0)
	if HairSettings.KEYS.has(key):
		return Catalog.place_of(Archetype.HAIR)
	if FacialHairSettings.PARTS.has(key):
		return Catalog.place_of(Archetype.FACIAL_HAIR)
	for place in Archetype.PLACES:
		if Archetype.PLACES[place][0] == key:
			return KIT - 1                                   # held: the kit's slots see what was filled before
	return NEVER


## Whether a policy is in force for a thing settled at `at`, for the person so far.
static func _in_force(p: CharacterPolicy, at: int, known: Dictionary, c: CharacterDef, own: Dictionary) -> bool:
	for kind in p.target["facts"]:
		if not known.has(kind) or not p.target["facts"][kind].has(known[kind]):
			return false
	var when: Dictionary = p.target["when"].duplicate()
	for key in when:
		if place_of(key) >= at:
			return false
	if when.has(Archetype.HAIR):
		var hair := c.hair_chosen()
		var wanted: Array = when[Archetype.HAIR] if when[Archetype.HAIR] is Array else [when[Archetype.HAIR]]
		if not wanted.has(HairSettings.style_of(hair, own)) and not Archetype._is_named(wanted, hair, Archetype.HAIR, own):
			return false
		when.erase(Archetype.HAIR)
	return Archetype._holds(when, c)


## Whether a policy is in force for a fact: its target asks only about facts settled before.
static func _in_force_for_fact(p: CharacterPolicy, known: Dictionary, settled: Dictionary) -> bool:
	if not p.target["when"].is_empty():
		return false
	for kind in p.target["facts"]:
		if not settled.has(kind) or not p.target["facts"][kind].has(known.get(kind, "")):
			return false
	return true


## A person: {"who": the character, "facts": {kind: value}, "why": {thing: {"by": the policy that won ("" for none),
## "beat": those in force that said it too, "limits": those that thinned it, "came": what it came out as}}}. The things are
## "fact:job", an aspect, "kit:hat". A fact's "by" may also be "given". {} if there is no such archetype.
static func roll(w: GameFile, archetype_id: String, number: int, given: Dictionary = {}) -> Dictionary:
	if not w.archetypes.has(archetype_id):
		return {}
	for problem in wrong_facts(w.facts, given):
		push_warning("rolling %s: %s" % [archetype_id, problem])
	var policies: Array[CharacterPolicy] = []               # in force or not, the top of the list first
	for link in w.archetypes[archetype_id]["links"]:
		if not link.has("off") and w.policies.has(link["policy"]):
			policies.append(w.policies[link["policy"]])
	var own := w.hair_styles
	var why := {}
	var known := _given(w.facts, given)
	var settled := {}
	for kind in w.facts:
		var id: String = kind["id"]
		if known.has(id):
			why["fact:" + id] = {"by": "given", "beat": [], "limits": [], "came": known[id]}
		else:
			var said := policies.filter(func(p: CharacterPolicy) -> bool: return p.mix.has(id) and _in_force_for_fact(p, known, settled))
			var usual: Array = kind["values"].map(func(v: Dictionary) -> Array: return [v["id"], v["common"]])
			var fits := func(o: Array) -> bool:
				var value := _value(kind, o[0])
				return not value.is_empty() and (not kind.has("in") or value["in"] == known.get(kind["in"], ""))
			var odds: Array = (said[0].mix[id] if not said.is_empty() else usual).filter(fits)
			var came: Variant = Archetype._pick(odds, Archetype._rng(number, "person/fact:" + id))
			if came != null:
				known[id] = came
			why["fact:" + id] = _reason(said, [], came)
		settled[id] = true

	var c := CharacterDef.create("%s_%d" % [archetype_id, number], w.archetypes[archetype_id]["name"])
	for thing in Catalog.entries():
		if not thing.get("after_kit", false) and (not c.body_child or thing.get("child", true)):
			why[thing["id"]] = _settle(w, thing["id"], policies, known, c, number)

	var order: Array[String] = []                           # the slots, those of the policies lowest in the list first
	for i in range(policies.size() - 1, -1, -1):
		for slot in policies[i].kit:
			if not order.has(slot["slot"]):
				order.append(slot["slot"])
	for name in order:
		var now := policies.filter(func(p: CharacterPolicy) -> bool: return _in_force(p, KIT, known, c, own))
		var said := now.filter(func(p: CharacterPolicy) -> bool: return not _slot(p, name).is_empty())
		if said.is_empty():
			continue
		var limits := now.filter(func(p: CharacterPolicy) -> bool: return p.limits.any(func(l: Dictionary) -> bool: return l.has("items")))
		var slot := _slot(said[0], name)
		var odds: Array = slot["choices"].map(func(o: Array) -> Array: return [_pieces(w, o[0]), o[1]])
		var rng := Archetype._rng(number, "person/kit:" + name)
		var pieces: Variant = Archetype._pick(Archetype._thinned(odds, _rules(limits), c, ""), rng)
		var came: Array = []
		for piece in (pieces if pieces != null else []):
			var item := w.item(piece["item"])
			if item == null:
				continue
			var chose := _palette(item, piece, now, rng)
			var made := _version(item, piece, now, number)
			if slot["at"] == Archetype.WORN:
				if c.worn.any(func(e: Dictionary) -> bool: return e["item"] == item.id):
					continue                             # boots of a uniform, and boots for everybody: one pair
				c.worn.append(ClothSymbols.entry(item.id, chose[0], piece.get("symbols"), piece.get("open"), made[0] if made[0] != item.version else ""))
			else:
				c.set(Archetype.PLACES[slot["at"]][0], item.id)
				c.set(Archetype.PLACES[slot["at"]][1], chose[0])
			came.append({"item": item.id, "palette": chose[0], "palette_by": chose[1]})
			if not item.versions.is_empty():
				came.back().merge({"version": made[0], "version_by": made[1]})
		why["kit:" + name] = _reason(said, limits, came)
	if HeldItemShape.two_handed(w.item(c.right_hand_id)):
		c.left_hand_id = ""                                # what takes both hands leaves the other with nothing
		c.left_hand_palette = ""
	for thing in Catalog.entries():
		if thing.get("after_kit", false):
			var one := _settle(w, thing["id"], policies, known, c, number)
			if one["by"] != "":                            # (told only where a policy says it: most people have none)
				if thing.has("on"):
					one["on"] = thing["on"].call(c, w)
				why[thing["id"]] = one
	for worn: Dictionary in c.worn:                         # each thing they wear on its own
		if ClothWear.can(w.worn_item(worn)):
			var aspect: String = ClothWear.ASPECT + worn["item"]
			var one := _settle(w, aspect, policies, known, c, number)
			if one["by"] != "":
				why[aspect] = one
	return {"who": c.duplicate_as(c.id, c.name), "facts": known, "why": why}


## Settle one thing of Catalog's for a person: roll it, give it to them, and say why it came out so.
static func _settle(w: GameFile, aspect: String, policies: Array[CharacterPolicy], known: Dictionary, c: CharacterDef, number: int) -> Dictionary:
	var own := w.hair_styles
	var at := place_of(aspect)
	var now := policies.filter(func(p: CharacterPolicy) -> bool: return _in_force(p, at, known, c, own))
	var said := now.filter(func(p: CharacterPolicy) -> bool: return p.people.has(aspect))
	var limits := now.filter(func(p: CharacterPolicy) -> bool:
		return p.limits.any(func(l: Dictionary) -> bool: return l.get("aspect", "") == aspect))
	var spec: Variant = said[0].people[aspect] if not said.is_empty() else null
	if spec == null and aspect == Archetype.GENITALS and not c.body_child:
		spec = Archetype.GENITALS_UNSAID
	if spec is Array:
		if aspect == Archetype.HAIR:
			spec = Archetype.each_style(spec, own)
		spec = Archetype._thinned(spec, _rules(limits), c, aspect, own)
	var came: Variant = null
	if spec != null:
		came = Archetype._rolled(spec, Archetype._rng(number, "person/" + aspect))
		Catalog.give(c, aspect, came, own, w)
	return _reason(said, limits, came)


static func _reason(said: Array, limits: Array, came: Variant) -> Dictionary:
	var ids := func(list: Array) -> Array: return list.map(func(p: CharacterPolicy) -> String: return p.id)
	return {"by": said[0].id if not said.is_empty() else "", "beat": ids.call(said.slice(1)), "limits": ids.call(limits), "came": came}


## The limits of these policies (in force already), as the rules an archetype's list is thinned by.
static func _rules(policies: Array) -> Array:
	var out: Array = []
	for p in policies:
		for limit in p.limits:
			out.append((limit as Dictionary).merged({"when": {}}))
	return out


static func _slot(p: CharacterPolicy, name: String) -> Dictionary:
	for slot in p.kit:
		if slot["slot"] == name:
			return slot
	return {}


## A choice's pieces, each outfit as the items it is now, in the outfit's palette and with its symbols unless a policy says others.
static func _pieces(w: GameFile, pieces: Array) -> Array:
	var out: Array = []
	for piece in pieces:
		if not piece.has("outfit"):
			out.append(piece)
			continue
		for entry in w.outfit(piece["outfit"]):
			out.append({"item": entry["item"], "else": entry["palette"], "symbols": entry.get("symbols"), "open": entry.get("open"), "version": entry.get("version", "")})
	return out


## The palette a piece is worn in, and the policy that said so ("" for none). The policy nearest the top whose names the
## item has decides; a piece that names palettes of its own keeps to those.
static func _palette(item: GarmentItem, piece: Dictionary, in_force: Array, rng: RandomNumberGenerator) -> Array:
	var allowed: Array = (piece.get("palettes", []) as Array).filter(item.has_palette)
	if allowed.is_empty():
		allowed = item.palette_names()               # (by name: a file read back has them in another order)
	for p in in_force:
		var narrowed := allowed.filter(func(name: String) -> bool: return p.palettes.has(name))
		if not narrowed.is_empty():
			return [String(narrowed[rng.randi_range(0, narrowed.size() - 1)]), p.id]
	if piece.has("else"):
		return [piece["else"], ""]
	return [String(allowed[rng.randi_range(0, allowed.size() - 1)]) if not allowed.is_empty() else "", ""]


## The version a garment is worn in, and the policy that said so, as _palette: of the ones policies say, an outfit's own, or any.
## Rolled by the garment alone, so that a garment given versions changes nothing else of anybody.
static func _version(item: GarmentItem, piece: Dictionary, in_force: Array, number: int) -> Array:
	if item.versions.is_empty():
		return [item.version, ""]
	var rng := Archetype._rng(number, "person/version:" + item.id)
	var names := item.version_names()
	for p in in_force:
		var narrowed := names.filter(func(name: String) -> bool: return p.versions.has(name))
		if not narrowed.is_empty():
			return [narrowed[rng.randi_range(0, narrowed.size() - 1)], p.id]
	if piece.has("version"):
		return [piece["version"] if item.versions.has(piece["version"]) else item.version, ""]
	return [names[rng.randi_range(0, names.size() - 1)], ""]


# ---------------------------------------------- archetypes made before policies --

const GROUP := "group"               ## the fact that stands for the group a person landed in

## The archetypes of before (Archetype: groups under groups, with rules) as policies: {"policies", "archetypes", "facts"}, as a
## file holds them. An archetype keeps its id, which the game asks for. A group is a policy; each condition its rules
## have is a policy of its own; the group a roll landed in is a fact, with the same odds.
static func from_archetypes(all: Dictionary) -> Dictionary:
	var ids: Array = all.keys()
	ids.sort()
	var policies := {}
	var made := {}                                         # group -> its policies, the one that wins first
	var leaves := {}                                       # group -> {group a roll of it may land in: how often}
	var ends := {}                                         # the groups a roll can land in: with one, there is no fact to tell
	for id in ids:
		leaves[id] = _leaves(all, all[id])
		if not (all[id] as Archetype).parent.is_empty():
			ends.merge(leaves[id])
	var tree := ends.size() > 1
	for id in ids:
		var a: Archetype = all[id]
		var facts := {} if a.parent.is_empty() or not tree else {GROUP: leaves[id].keys()}
		made[id] = {"instead": [], "base": id, "limits": []}
		policies[id] = {"name": a.name, "target": {"facts": facts}, "people": a.people, "kit": a.kit, "palettes": a.palettes}
		for i in a.rules.size():
			var rule: Dictionary = a.rules[i]
			var target := {"facts": facts, "when": rule["when"]}
			var into := ""
			if rule.has("is"):
				into = "%s_rule_%d" % [id, i + 1]
				policies[into] = {"name": "", "target": target, "people": rule["is"]}
				made[id]["instead"].push_front(into)          # of two that hold the later one won
			else:
				for other in made[id]["limits"]:
					if policies[other]["target"] == target:
						into = other
				if into.is_empty():
					into = "%s_rule_%d" % [id, i + 1]
					policies[into] = {"name": "", "target": target, "limits": []}
					made[id]["limits"].append(into)
				var limit := rule.duplicate(true)
				limit.erase("when")
				policies[into]["limits"].append(limit)
			policies[into]["name"] = "%s, when %s" % [a.name, when_words(rule["when"])]
	var archetypes := {}
	for id in ids:
		var a: Archetype = all[id]
		var near: Array = []                                  # the groups it takes from and those under it, the deepest first
		for other in ids:
			var line := Archetype.line_of(all, all[other])
			if line.has(a) or Archetype.line_of(all, a).has(all[other]):
				near.append([line.size(), other])
		near.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0] or (x[0] == y[0] and x[1] < y[1]))
		var order: Array = []
		if tree:
			var odds: Array = []
			for leaf in leaves[id]:
				odds.append([leaf, leaves[id][leaf]])
			policies[id + "_groups"] = {"name": "%s: which group" % a.name, "mix": {GROUP: odds}}
			order.append(id + "_groups")
		for part in ["instead", "base", "limits"]:
			for entry in near:
				var of: Variant = made[entry[1]][part]
				order.append_array(of if of is Array else [of])
		archetypes[id] = {"name": a.name, "links": order.map(func(p: String) -> Dictionary: return {"policy": p})}
	var groups: Array = []                                  # those a roll can land in
	for id in ids:
		if leaves[id].has(id):
			groups.append({"id": id, "name": all[id].name, "common": 4})
	return {"policies": policies, "archetypes": archetypes, "facts": [{"id": GROUP, "name": "Group", "values": groups}] if tree else []}


static func _leaves(all: Dictionary, group: Archetype) -> Dictionary:
	var below := Archetype.under(all, group.id)
	var total := 0.0
	for a in below:
		total += a.common
	if total <= 0.0:
		return {group.id: 1.0}
	var out := {}
	for a in below:
		if a.common > 0.0:
			var of := _leaves(all, a)
			for leaf in of:
				out[leaf] = of[leaf] * a.common / total
	return out


## A condition in words: "body type 0 to 50 and age lines senior or elderly".
static func when_words(when: Dictionary) -> String:
	var said: Array[String] = []
	for key in when:
		var want: Variant = when[key]
		var words := str(want)
		if want is Dictionary:
			words = "%s to %s" % [want.get("from", 0), want.get("to", 100)]
		elif want is Array:
			words = " or ".join(PackedStringArray(want.map(func(v: Variant) -> String: return str(v))))
		elif want is bool:
			words = "yes" if want else "no"
		said.append("%s %s" % [String(key).trim_suffix("_id").replace("_", " "), words.replace("_", " ")])
	return " and ".join(PackedStringArray(said)) if not said.is_empty() else "anybody"
