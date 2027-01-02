@tool
class_name SharedPeople
extends RefCounted

## The part of a game file that both the editor and the game change (owner, 2027-01: "There is one thing I'm going to be having
## both you and the game save, the archetype policies"; docs/SHARED_FILE.md): policies, archetypes and facts, in people.json.
##
## Each program knows how they were when it last read them. What only one of them changed since is kept, whoever's it is; what
## both changed, each its own way, is a clash, and the person picks. A piece is one policy, one archetype (its name and its list),
## one kind of fact, or one value of a kind: pieces are never mixed inside.
##
## Everything here is values in, values out: GameFile reads and writes.

const SECTIONS: Array[String] = ["policies", "archetypes", "facts"]
const POLICY := "policy"
const ARCHETYPE := "archetype"
const KIND := "kind"                 ## of fact: City
const VALUE := "value"               ## of a kind: Coco


## People as pieces, in order: {"policy/miners": {...}, "archetype/guard": {...}, "kind/city": {...}, "value/city/coco": {...}}, each read
## as a game file reads it, so that two that mean the same are the same.
static func pieces(people: Dictionary) -> Dictionary:
	var out := {}
	var policies: Dictionary = CharacterPolicy.all_from_json(people["policies"] if people.get("policies") is Dictionary else {})
	for id in policies:
		out["%s/%s" % [POLICY, id]] = JsonIO.normalize_numbers((policies[id] as CharacterPolicy).to_json())
	var archetypes := PersonRoll.clean_archetypes(people["archetypes"] if people.get("archetypes") is Dictionary else {})
	for id in archetypes:
		out["%s/%s" % [ARCHETYPE, id]] = archetypes[id]
	for kind: Dictionary in PersonRoll.clean_facts(people.get("facts", [])):
		var bare := kind.duplicate()
		bare.erase("values")
		out["%s/%s" % [KIND, kind["id"]]] = bare
		for value: Dictionary in kind["values"]:
			out["%s/%s/%s" % [VALUE, kind["id"], value["id"]]] = value
	return out


## And back: {"policies", "archetypes", "facts"}.
static func whole(from: Dictionary) -> Dictionary:
	var policies := {}
	var archetypes := {}
	var kinds := {}
	for key: String in from:
		var at := key.split("/", true, 1)
		match at[0]:
			POLICY: policies[at[1]] = from[key].duplicate(true)
			ARCHETYPE: archetypes[at[1]] = from[key].duplicate(true)
			KIND:
				kinds[at[1]] = from[key].duplicate(true)
				kinds[at[1]]["values"] = []
	for key: String in from:
		if key.begins_with(VALUE + "/"):
			for kind in kinds:
				if key.begins_with("%s/%s/" % [VALUE, kind]) and key == "%s/%s/%s" % [VALUE, kind, from[key]["id"]]:
					kinds[kind]["values"].append(from[key].duplicate(true))
	return {"policies": policies, "archetypes": archetypes, "facts": _above_first(kinds)}


## Kinds of fact, each after the one it is in (region, then city), otherwise in the order they are in.
static func _above_first(kinds: Dictionary) -> Array:
	var out: Array = []
	var done := {}
	while done.size() < kinds.size():
		var before := done.size()
		for id in kinds:
			if not done.has(id) and (not kinds[id].has("in") or done.has(kinds[id]["in"]) or not kinds.has(kinds[id]["in"])):
				done[id] = true
				out.append(kinds[id])
		if done.size() == before:                        # a ring of them, which no program makes: as they are
			for id in kinds:
				if not done.has(id):
					done[id] = true
					out.append(kinds[id])
	return out


## Put two sides' changes together. All are pieces(): `base`, how they were when this side last read them; `ours`; `theirs`, what the
## file has now. `picks`: {a clash's "mark": true for theirs}.
##
## {"pieces": the two together (ours where they clash and none is picked), "clashes": [{"key", "mark", "ours", "theirs"}], a side that
## deleted it null, "took": what changed for us, {key: {"was": [how it was for us], "now"}}, "base": what to go by the next time: theirs, but for a clash as it was}
static func merge(base: Dictionary, ours: Dictionary, theirs: Dictionary, picks: Dictionary = {}) -> Dictionary:
	var out := {}
	var next := {}
	var clashes: Array = []
	for key: String in _order(base, ours, theirs):
		var b: Variant = base.get(key)
		var o: Variant = ours.get(key)
		var t: Variant = theirs.get(key)
		var mine: Variant = o
		var known: Variant = t
		if not same(o, t) and not same(t, b):
			if same(o, b):
				mine = t
			else:
				var mark := "%s %s" % [key, (text(o) + "\n" + text(t)).md5_text()]
				if picks.has(mark):
					mine = t if picks[mark] else o
				else:
					known = b
					clashes.append({"key": key, "mark": mark, "ours": o, "theirs": t})
		if mine != null:
			out[key] = mine
		if known != null:
			next[key] = known
	_keep_needed(out, [ours, theirs, base])
	var took := {}
	for key: String in _order(base, ours, out):
		if not same(out.get(key), ours.get(key)):
			took[key] = {"was": [base.get(key), ours.get(key)], "now": out.get(key)}
	return {"pieces": out, "clashes": clashes, "took": took, "base": next}


## What was taken in (merge's "took"), put into how things were at some earlier step too, so that undoing to it does not take it back out.
## `people`: as GameFile.people has them. What this side had made of a piece at that step stays.
static func carried(people: Dictionary, took: Dictionary) -> Dictionary:
	var all := pieces(people)
	for key in took:
		if took[key]["was"].any(func(was: Variant) -> bool: return same(was, all.get(key))):
			if took[key]["now"] == null:
				all.erase(key)
			else:
				all[key] = took[key]["now"]
	_keep_needed(all, [took.keys().reduce(func(out: Dictionary, key: String) -> Dictionary:
		if took[key]["now"] != null:
			out[key] = took[key]["now"]
		return out, {})])
	return whole(all)


static func same(a: Variant, b: Variant) -> bool:
	return text(a) == text(b)


## A piece as text, the same for the same piece: numbers alike, whole or not, and its fields in one order.
static func text(piece: Variant) -> String:
	return JSON.stringify(JsonIO.normalize_numbers(piece), "", true, true)


## Every key there is, in our order, unless only they changed theirs; then those the others have.
static func _order(base: Dictionary, ours: Dictionary, theirs: Dictionary) -> Array:
	var both := func(a: Dictionary, b: Dictionary) -> Array: return a.keys().filter(func(key: String) -> bool: return b.has(key))
	var moved: bool = both.call(base, ours) == both.call(ours, base)          # ours is as it was
	var out := {}
	for from: Dictionary in ([theirs, ours, base] if moved else [ours, theirs, base]):
		for key in from:
			out[key] = true
	return out.keys()


## One side deleted something that what the other side added needs: it stays. (A policy an archetype lists; the region a city is in.)
static func _keep_needed(out: Dictionary, from: Array) -> void:
	var looking := out.keys()
	while not looking.is_empty():
		var key: String = looking.pop_back()
		var needs: Array[String] = []
		if key.begins_with(ARCHETYPE + "/"):
			for link: Dictionary in out[key]["links"]:
				needs.append("%s/%s" % [POLICY, link["policy"]])
		elif key.begins_with(KIND + "/") and out[key].has("in"):
			needs.append("%s/%s" % [KIND, out[key]["in"]])
		elif key.begins_with(VALUE + "/"):
			var kind := key.trim_prefix(VALUE + "/").trim_suffix("/" + String(out[key]["id"]))
			needs.append("%s/%s" % [KIND, kind])
			for side: Dictionary in [out] + from:
				if out[key].has("in") and side.has("%s/%s" % [KIND, kind]) and side["%s/%s" % [KIND, kind]].has("in"):
					needs.append("%s/%s/%s" % [VALUE, side["%s/%s" % [KIND, kind]]["in"], out[key]["in"]])
					break
		for need in needs:
			if out.has(need):
				continue
			for side: Dictionary in from:
				if side.has(need):
					out[need] = side[need]
					looking.append(need)
					break


## A piece's name for the person: "the policy Miners", "Coco (city)".
static func words(key: String, piece: Variant) -> String:
	var name: String = piece["name"] if piece is Dictionary else key.get_slice("/", key.get_slice_count("/") - 1)
	match key.get_slice("/", 0):
		POLICY: return "Policy: %s" % name
		ARCHETYPE: return "Archetype: %s" % name
		KIND: return "Fact: %s" % name
	return "%s: %s" % [key.get_slice("/", 1).capitalize(), name]


## What a clash is about, in a few words: the fields that are not alike, or who deleted it.
static func differs(clash: Dictionary) -> String:
	if clash["ours"] == null or clash["theirs"] == null:
		return "deleted here, changed there" if clash["ours"] == null else "changed here, deleted there"
	var said: Array[String] = []
	for field in clash["ours"].merged(clash["theirs"]):
		if same(clash["ours"].get(field), clash["theirs"].get(field)):
			continue
		if field == "name":
			said.append("named \"%s\" there" % clash["theirs"]["name"])
		else:
			said.append("the list" if field == "links" else String(field))
	return ", ".join(said)
