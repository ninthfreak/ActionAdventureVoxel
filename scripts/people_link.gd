class_name PeopleLink
extends RefCounted
## Claude's way to the policies, archetypes and facts of the shared game file (docs/shared-game-file.md), for MapLink.
## Both this game and the editor save those. GameFile puts the two together, piece by piece (SharedPeople), so here
## the file is only kept open: what was changed since it was read is how the two are told apart.
##
## GameFile leaves out of a policy what it cannot understand, without a word. Here that is said, and nothing changes.

const TOOLS: Array[String] = ["list_people", "get_policy", "set_policy", "set_archetype", "set_facts", "delete_people",
	"roll_people", "save_people", "drop_people_changes"]
const STEPS := {1: "rare", 2: "less", 4: "usual", 8: "more", 16: "most"}            ## the editor's, for how common
const PARTS: Array[String] = ["name", "target", "people", "kit", "palettes", "versions", "mix", "limits"]
const MOST_ROLLED := 500
const NEAR := 0.01                                    ## numbers this close are one: 0.33 is a third
const NOT_IN_IT := "The open map is not in a shared game file, so there are no policies to work on. Ask the person to open one of that file's maps (File > Open)."

var world: Node
var _games := {}                                      # path -> the GameFile kept open
var _stamps := {}                                     # path -> what the file was when it was read
var _shared := {}                                     # path -> whether an editor that shares the policies has saved it
var _game: GameFile
var _news := ""

func answer_to(tool: String, args: Dictionary) -> Dictionary:
	args = JsonIO.normalize_numbers(args)
	var why := _open()
	if why:
		return MapLink._bad(why)
	if tool in ["set_policy", "set_archetype", "set_facts", "delete_people", "save_people"] and not _shared[_game.on_disk]:
		return MapLink._bad("Nothing was changed. %s was last saved by an older editor, which keeps the policies to itself. Ask the person to save it once in the newest Character Maker." % _game.on_disk.get_file())
	match tool:
		"list_people": return _list(str(args.get("about", "people")))
		"get_policy": return _get_policy(str(args.get("id")))
		"set_policy": return _set_policy(args)
		"set_archetype": return _set_archetype(args)
		"set_facts": return _set_facts(args)
		"delete_people": return _delete(args)
		"roll_people": return _roll(args)
		"save_people": return _save(args)
	return _drop()

## Have the open map's game file as it is now, with what was changed here and not saved still in it. "" or why not.
func _open() -> String:
	_news = ""
	if not GamePackage.holds(world.current_path):
		return NOT_IN_IT
	var path := GamePackage.package_of(world.current_path)
	var stamp := FileAccess.get_md5(path)
	_game = _games.get(path)
	if _game and stamp == _stamps[path]:
		return ""
	var fresh := GameFile.load_from(path)
	if not fresh:
		return "%s cannot be read: %s." % [path.get_file(), GameFile.last_error()]
	if _game:
		fresh.policies = _game.policies
		fresh.archetypes = _game.archetypes
		fresh.facts = _game.facts
		fresh.had_people = _game.had_people
		if fresh.take_in():
			_news = "\nThe editor saved since. Taken in: %s." % ", ".join(fresh.took.keys().map(func(key: String) -> String:
				return SharedPeople.words(key, fresh.took[key]["now"]) + (" (deleted)" if fresh.took[key]["now"] == null else "")))
	var zip := ZIPReader.new()
	_shared[path] = zip.open(path) == OK and zip.file_exists(GameFile.PEOPLE_JSON)
	_games[path] = fresh
	_stamps[path] = stamp
	_game = fresh
	return ""

## An answer that went well, with what has still to be saved.
func _good(text: String) -> Dictionary:
	var now := SharedPeople.pieces(_game.people())
	var changed: Array[String] = []
	for key: String in now.merged(_game.had_people):
		if not SharedPeople.same(now.get(key), _game.had_people.get(key)):
			changed.append(SharedPeople.words(key, now.get(key)) + ("" if now.has(key) else " (deleted)"))
	return MapLink._good(text + _news + ("" if changed.is_empty() else
		"\nNot saved yet: %s. save_people saves them; Ctrl+S in the game saves only the map." % ", ".join(changed)))

static func _wrong(problems: Array) -> Dictionary:
	return MapLink._bad("Nothing was changed.\n- " + "\n- ".join(problems))

static func _said(list: Array) -> String:
	return ", ".join(list) if list else "none"

# --- Reading ------------------------------------------------------------------

func _list(about: String) -> Dictionary:
	var lines: Array[String] = []
	match about:
		"people":
			lines.append("Archetypes, each with its policies, the one that wins first:")
			for id in _game.archetype_ids():
				var kind := _game.archetype(id)
				lines.append("  %s (%s): %s" % [id, kind["name"], _said(kind["links"].map(func(link: Dictionary) -> String:
					return link["policy"] + (" (off)" if link.has("off") else "")))])
			lines.append("Policies:")
			for id in _game.policy_ids():
				lines.append("  %s (%s): for %s; sets %s" % [id, _game.policy(id).name, _target_words(id), _sets_words(id)])
			lines.append("Facts: " + JSON.stringify(_game.facts))
		"values":
			for id in Catalog.ids():
				lines.append("%s: %s %s" % [id, Catalog.entry(id)["is"], _can_be(id)])
			lines.append("In this order they are settled, the kit (clothes and what is held) before the symbols and 'open'.")
		"items":
			for of: Array in [["Worn", _game.clothing_ids()], ["Held or carried", _game.held_ids()]]:
				lines.append("%s, with the palettes:" % of[0])
				for id: String in of[1]:
					var item := _game.item(id)
					lines.append("  %s: %s%s" % [id, _said(item.palette_names()),
						"" if item.versions.is_empty() else "; versions " + _said(item.version_names())])
			lines.append("Outfits: " + _said(_game.outfits.keys()))
		_:
			return MapLink._bad("about is people, values or items.")
	return _good("\n".join(lines))

func _target_words(id: String) -> String:
	var target := _game.policy(id).target
	var said: Array[String] = []
	for part: String in target:
		for key: String in target[part]:
			said.append("%s %s" % [key, JSON.stringify(target[part][key])])
	return " and ".join(said) if said else "everybody"

func _sets_words(id: String) -> String:
	var policy := _game.policy(id)
	return _said(policy.people.keys() + policy.kit.map(func(slot: Dictionary) -> String: return "kit " + slot["slot"])
		+ ["palettes", "versions", "mix", "limits"].filter(func(part: String) -> bool: return not policy.get(part).is_empty()))

func _get_policy(id: String) -> Dictionary:
	if not _game.policy(id):
		return MapLink._bad(_no_policy(id))
	return _good("%s\nIn the archetypes: %s" % [JSON.stringify(_game.policy(id).to_json()), _said(_game.archetypes_with(id))])

func _no_policy(id: String) -> String:
	return "There is no policy %s. There are: %s." % [id, _said(_game.policy_ids())]

func _no_archetype(id: String) -> String:
	return "There is no archetype %s. There are: %s." % [id, _said(_game.archetype_ids())]

# --- Changing -----------------------------------------------------------------

func _set_policy(args: Dictionary) -> Dictionary:
	var values: Variant = args.get("values")
	if not values is Dictionary:
		return _wrong(["values is an object of %s, any of them." % _said(PARTS)])
	var id: String = str(args.get("id", ""))
	var before := _game.policy(id)
	if id and not before:
		return _wrong([_no_policy(id)])
	var data := before.to_json() if before else {}
	for part: String in values:
		if part == "people" and values[part] is Dictionary:       # only the aspects given change
			data[part] = data.get(part, {}).merged(values[part], true)
			for aspect: String in values[part]:
				if values[part][aspect] == null:
					data[part].erase(aspect)
		else:
			data[part] = values[part]
	var wrong: Array[String] = []
	if not data.get("name") is String or data["name"].strip_edges().is_empty():
		wrong.append("A policy needs a name.")
	var into: String = str(args.get("link_to", ""))
	if into and not _game.archetypes.has(into):
		wrong.append(_no_archetype(into))
	var after := CharacterPolicy.from_json(id, data)
	for part: String in data:
		if part not in PARTS:
			wrong.append("%s is not part of a policy. The parts are: %s." % [part, _said(PARTS)])
		else:
			_lost(data[part], after.to_json().get(part), part, wrong)
	if wrong.is_empty():                              # what was wrong with it before is not in the way
		var old: Array = _problems(before) if before else []
		wrong.assign(_problems(after).filter(func(one: String) -> bool: return one not in old))
	if wrong:
		return _wrong(wrong)
	if not before:
		after.id = _game.unique_policy_id(data["name"])
	_game.add_policy(after)
	if into and not _game.archetype(into)["links"].any(func(link: Dictionary) -> bool: return link["policy"] == after.id):
		_game.archetype(into)["links"].push_front({"policy": after.id})
	var used := _game.archetypes_with(after.id)
	return _good("%s the policy %s (%s), for %s; it sets %s. %s" % ["Changed" if before else "Made", after.id, after.name,
		_target_words(after.id), _sets_words(after.id),
		"It is in: %s." % _said(used) if used else "It is in no archetype yet, so it does nothing: link_to puts it in one."])

func _set_archetype(args: Dictionary) -> Dictionary:
	var id: String = str(args.get("id", ""))
	if id and not _game.archetypes.has(id):
		return _wrong([_no_archetype(id)])
	var was := _game.archetype(id)
	var name: Variant = args.get("name", was.get("name", ""))
	var links: Variant = args.get("policies", was.get("links", []))
	var wrong: Array[String] = []
	if not name is String or name.strip_edges().is_empty():
		wrong.append("An archetype needs a name.")
	if not links is Array:
		wrong.append("policies is the whole list, the one that wins first.")
		links = []
	var list: Array = links.map(func(link: Variant) -> Variant: return {"policy": link} if link is String else link)
	var seen := []
	for link: Variant in list:
		if not link is Dictionary or not link.get("policy") is String or not _game.policy(link["policy"]):
			wrong.append("%s is no policy. There are: %s." % [JSON.stringify(link), _said(_game.policy_ids())])
		elif link["policy"] in seen:
			wrong.append("%s is in the list twice." % link["policy"])
		else:
			seen.append(link["policy"])
	if wrong:
		return _wrong(wrong)
	if not id:
		id = _game.unique_archetype_id(name)
	_game.add_archetype(id, name, list)
	return _good("%s the archetype %s (%s): %s." % ["Changed" if was else "Made", id, name, _said(seen)])

func _set_facts(args: Dictionary) -> Dictionary:
	var given: Variant = args.get("facts")
	if not given is Array:
		return _wrong(["facts is the whole list of kinds."])
	var clean := PersonRoll.clean_facts(given)
	var wrong: Array[String] = []
	_lost(given, clean, "facts", wrong)
	var old_trouble := {}
	for id in _game.policy_ids():
		old_trouble[id] = _problems(_game.policy(id))
	if wrong.is_empty() and args.get("anyway") != true:
		for kind: Dictionary in _game.facts:
			for value: String in PersonRoll.values_of(_game.facts, kind["id"]):
				var maps := _game.maps_using("fact", kind["id"], value)
				if value not in PersonRoll.values_of(clean, kind["id"]) and maps:
					wrong.append("%s would be gone, and these maps use it: %s. Ask the person; anyway: true does it." % [value, _said(maps)])
	if wrong:
		return _wrong(wrong)
	_game.facts = clean
	_game.mark_dirty()
	var trouble: Array[String] = []
	for id: String in old_trouble:
		for one: String in _problems(_game.policy(id)):
			if one not in old_trouble[id]:
				trouble.append("\n- %s: %s" % [id, one])
	return _good("The facts are: " + JSON.stringify(clean) + ("\nPolicies to put right:" + "".join(trouble) if trouble else ""))

func _delete(args: Dictionary) -> Dictionary:
	var id := str(args.get("id"))
	match args.get("what"):
		"policy":
			if not _game.policy(id):
				return _wrong([_no_policy(id)])
			var was_in := _game.archetypes_with(id)
			_game.remove_policy(id)
			return _good("Deleted the policy %s. It was in: %s." % [id, _said(was_in)])
		"archetype":
			if not _game.archetypes.has(id):
				return _wrong([_no_archetype(id)])
			var maps := _game.maps_using("archetype", id)
			if maps and args.get("anyway") != true:
				return _wrong(["These maps use %s: %s. Ask the person; anyway: true does it." % [id, _said(maps)]])
			_game.remove_archetype(id)
			return _good("Deleted the archetype %s. Its policies stay." % id)
	return _wrong(["what is policy or archetype."])

func _drop() -> Dictionary:
	_games.erase(_game.on_disk)
	var why := _open()
	return MapLink._bad(why) if why else _good("The policies, archetypes and facts are as the file has them.")

# --- Saving -------------------------------------------------------------------

func _save(args: Dictionary) -> Dictionary:
	var picks := {}
	var answers: Variant = args.get("answers", {})
	if not answers is Dictionary or not answers.values().all(func(one: Variant) -> bool: return one is String and one in ["mine", "file"]):
		return _wrong(["answers is {a mark: \"mine\" or \"file\"}."])
	for mark: String in answers:
		picks[mark] = answers[mark] == "file"
	var why := GamePackage.back_up(_game.on_disk)
	if not why:
		why = _game.save_people(picks)
	if why == GameFile.CLASH:
		return MapLink._bad("Nothing was saved. The editor changed the same things, another way. Ask the person which to keep, for each, and call save_people again with answers {mark: \"mine\" or \"file\"}:\n"
			+ "\n".join(_game.clashes.map(func(clash: Dictionary) -> String:
				return "- %s\n    mark: %s\n    mine: %s\n    file: %s" % [
					SharedPeople.words(clash["key"], clash["ours"] if clash["ours"] else clash["theirs"]), clash["mark"],
					JSON.stringify(clash["ours"]) if clash["ours"] else "deleted", JSON.stringify(clash["theirs"]) if clash["theirs"] else "deleted"])))
	if why:
		return MapLink._bad("Nothing was saved. " + why)
	return _good("Saved in %s. The editor takes it in by itself." % _game.on_disk.get_file())

# --- Rolling ------------------------------------------------------------------

func _roll(args: Dictionary) -> Dictionary:
	var id := str(args.get("id"))
	var first: Variant = args.get("number", 1)
	var count: Variant = args.get("count", 100)
	var given: Variant = args.get("facts", {})
	if not _game.archetypes.has(id):
		return MapLink._bad(_no_archetype(id))
	if not first is int or first < 1 or not count is int or count < 1 or count > MOST_ROLLED:
		return MapLink._bad("number is 1 or more, and count 1 to %d." % MOST_ROLLED)
	if not given is Dictionary or PersonRoll.wrong_facts(_game.facts, given):
		return MapLink._bad("facts: " + (_said(PersonRoll.wrong_facts(_game.facts, given)) if given is Dictionary else "{kind: value}."))
	var tally := {}
	var by := {}
	for i: int in count:
		var why: Dictionary = PersonRoll.roll(_game, id, first + i, given)["why"]
		for thing: String in why:
			if why[thing]["by"]:
				var counts: Dictionary = tally.get_or_add(thing, {})
				var came := _came_words(thing, why[thing]["came"])
				counts[came] = counts.get(came, 0) + 1
				by.get_or_add(thing, {})[why[thing]["by"]] = true
	var lines: Array[String] = ["%s, %d of them from number %d. What came up, and which policies said so:" % [id, count, first]]
	for thing: String in tally:
		var counts: Dictionary = tally[thing]
		var order := counts.keys()
		order.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b] or counts[a] == counts[b] and a < b)
		lines.append("  %s [%s]: %s" % [thing, _said(by[thing].keys()), ", ".join(order.map(func(one: String) -> String:
			return "%s %d%%" % [one, roundi(100.0 * counts[one] / count)] if count > 1 else one))])
	return _good("\n".join(lines))

func _came_words(thing: String, came: Variant) -> String:
	if came == null:
		return "nothing left to choose"
	if came is Array:                                 # a slot's pieces
		return " + ".join(came.map(func(piece: Dictionary) -> String: return "%s (%s)" % [piece["item"], piece["palette"]])) if came else "nothing"
	if came is Dictionary:
		return Catalog.entry(thing)["describe"].call(came, _game.hair_styles) if Catalog.entry(thing).has("describe") else JSON.stringify(came)
	if Catalog.is_number(thing) and Catalog.entry(thing)["high"] - Catalog.entry(thing)["low"] > 10:
		var low := mini(int(came) / 20, 4) * 20
		return "%d to %d" % [low, low + 20]
	return str(came)

# --- What is wrong with a policy ----------------------------------------------

## What was given and is not there once GameFile has read it.
static func _lost(given: Variant, kept: Variant, where: String, out: Array[String]) -> void:
	if (given is Dictionary or given is Array) and given.is_empty() and (kept == null or typeof(kept) == typeof(given) and kept.is_empty()):
		return
	if given is Dictionary and kept is Dictionary:
		for key: Variant in given:
			_lost(given[key], kept.get(key), "%s, %s" % [where, key], out)
	elif given is Array and kept is Array and given.size() == kept.size():
		for i: int in given.size():
			_lost(given[i], kept[i], "%s, number %d" % [where, i + 1], out)
	elif given is Array and kept is Array:
		out.append("%s: only %d of %d could be understood, or some are there twice: %s" % [where, kept.size(), given.size(), JSON.stringify(given)])
	elif (given is int or given is float) and (kept is int or kept is float):
		if absf(given - kept) >= NEAR:
			out.append("%s: %s is not possible." % [where, given])
	elif not SharedPeople.same(given, kept):
		out.append("%s: %s could not be understood." % [where, JSON.stringify(given)])

## What is in a policy that there is not, and what of it could never be in force.
func _problems(policy: CharacterPolicy) -> Array[String]:
	var out: Array[String] = []
	var about: Array = policy.people.keys()
	for aspect: String in policy.people:
		var spec: Variant = policy.people[aspect]
		if spec is Dictionary:
			_check_choice(aspect, spec, "people, " + aspect, out)
		else:
			for choice: Array in spec:
				_check_choice(aspect, choice[0], "people, " + aspect, out)
				_check_step(choice[1], "people, " + aspect, out)
	for slot: Dictionary in policy.kit:
		var where: String = "kit, " + slot["slot"]
		for choice: Array in slot["choices"]:
			_check_step(choice[1], where, out)
			if slot["at"] != Archetype.WORN and choice[0].size() > 1:
				out.append("%s: only one thing goes in the %s." % [where, slot["at"]])
			for piece: Dictionary in choice[0]:
				_check_piece(piece, slot["at"], where, out)
		if slot["choices"].is_empty():
			out.append("%s: it has no choices." % where)
	var palettes := {}
	var versions := {}
	for id in _game.clothing_ids() + _game.held_ids():
		for palette: String in _game.item(id).palette_names():
			palettes[palette] = true
		if not _game.item(id).versions.is_empty():
			for version: String in _game.item(id).version_names():
				versions[version] = true
	for of: Array in [["palettes", policy.palettes, palettes], ["versions", policy.versions, versions]]:
		for one: String in of[1]:
			if not of[2].has(one):
				out.append("%s: no item has %s." % [of[0], one])
	var kinds: Array = _game.facts.map(func(kind: Dictionary) -> String: return kind["id"])
	for kind: String in policy.mix:
		for choice: Array in policy.mix[kind]:
			_check_fact(kind, choice[0], "mix", out)
			_check_step(choice[1], "mix, " + kind, out)
		if not policy.target["when"].is_empty() or policy.target["facts"].keys().any(func(other: String) -> bool: return kinds.find(other) >= kinds.find(kind)):
			out.append("mix, %s: it is settled before what the target asks about, so this could never be in force." % kind)
	for limit: Dictionary in policy.limits:
		if limit.has("times") and (limit.has("only") or not Archetype.RULE_TIMES.values().has(float(limit["times"]))):
			out.append("limits: times is 0.1, 0.33 or 0.67, or left out for never, and does not go with only.")
		for id: String in limit.get("items", []):
			if not _game.item(id):
				out.append("limits: there is no item %s." % id)
		if limit.has("aspect"):
			about.append(limit["aspect"])
			for choice: Variant in limit.get("only", limit.get("not", [])):
				_check_choice(limit["aspect"], choice, "limits, " + limit["aspect"], out)
	_check_target(policy.target, about, out)
	return out

func _check_target(target: Dictionary, about: Array, out: Array[String]) -> void:
	for kind: String in target["facts"]:
		if target["facts"][kind].is_empty():
			out.append("target, %s: an empty list is nobody." % kind)
		for value: String in target["facts"][kind]:
			_check_fact(kind, value, "target", out)
	var held := Archetype.PLACES.values().map(func(place: Array) -> String: return place[0])
	for key: String in target["when"]:
		var where := "target, when " + key
		var want: Variant = target["when"][key]
		if key not in held and (not Catalog.has(key) or Catalog.after_kit(key) or key == Archetype.FACIAL_HAIR):
			out.append("%s: a target cannot ask about that." % where)
			continue
		for aspect: String in about:
			if PersonRoll.place_of(key) >= PersonRoll.place_of(aspect):
				out.append("%s: %s is settled before it, so this could never be in force." % [where, aspect])
		if Catalog.is_number(key):
			if not want is Dictionary or want.is_empty():
				out.append("%s: a range, {\"from\": 0, \"to\": 50}, or one end of it." % where)
			else:
				_check_range(key, want, where, out)
		elif Catalog.is_switch(key):
			if not want is bool:
				out.append("%s: true or false." % where)
		elif not want is Array or want.is_empty():
			out.append("%s: a list of what it may be." % where)
		else:
			for one: Variant in want:
				if key in held:
					if one not in _game.held_ids():
						out.append("%s: %s is nothing that is held." % [where, JSON.stringify(one)])
				elif key == Archetype.GENITALS:
					if one not in LowpolySkin.GENITALS:
						out.append("%s: one of %s." % [where, _said(LowpolySkin.GENITALS)])
				elif not one is String:
					out.append("%s: a list of words." % where)
				else:
					_check_choice(key, one, where, out)

func _check_step(step: Variant, where: String, out: Array[String]) -> void:
	if not STEPS.has(step):
		out.append("%s: how common is 1, 2, 4, 8 or 16, not %s." % [where, step])

func _check_fact(kind: String, value: String, where: String, out: Array[String]) -> void:
	if value not in PersonRoll.values_of(_game.facts, kind):
		out.append("%s: there is no %s %s (set_facts makes them). There are: %s." % [where, kind, value, _said(PersonRoll.values_of(_game.facts, kind))])

func _check_piece(piece: Dictionary, at: String, where: String, out: Array[String]) -> void:
	var worn := at == Archetype.WORN
	if piece.has("outfit"):
		if not worn or not _game.outfits.has(piece["outfit"]):
			out.append("%s: an outfit is worn, and one of: %s." % [where, _said(_game.outfits.keys())])
		return
	if piece["item"] not in (_game.clothing_ids() if worn else _game.held_ids()):
		out.append("%s: %s is nothing that is %s." % [where, piece["item"], "worn" if worn else "held"])
		return
	for palette: String in piece.get("palettes", []):
		if not _game.item(piece["item"]).has_palette(palette):
			out.append("%s: %s has no palette %s. It has: %s." % [where, piece["item"], palette, _said(_game.item(piece["item"]).palette_names())])

func _check_range(aspect: String, ends: Dictionary, where: String, out: Array[String]) -> void:
	var entry := Catalog.entry(aspect)
	if ends.values().any(func(end: float) -> bool: return end < entry["low"] or end > entry["high"]) \
			or ends.get("from", entry["low"]) > ends.get("to", entry["high"]):
		out.append("%s: from %d up to %d, not %s." % [where, entry["low"], entry["high"], JSON.stringify(ends)])

func _check_choice(aspect: String, choice: Variant, where: String, out: Array[String]) -> void:
	if Catalog.is_switch(aspect):
		return
	if Catalog.is_number(aspect):
		_check_range(aspect, choice if choice is Dictionary else {"from": choice, "to": choice}, where, out)
	elif choice is Dictionary:
		if aspect in ["glasses", "mask"] and not choice.has(aspect):
			out.append("%s: a set of values has to give %s itself." % [where, aspect])
		for field: String in choice:
			if field not in Catalog.entry(aspect).get("fields", []) or not _fits(field, choice[field]):
				out.append("%s: %s cannot be %s." % [where, field, JSON.stringify(choice[field])])
	elif choice not in _words(aspect) and not (Catalog.entry(aspect)["kind"] == Catalog.COLOR and GameColors.has(choice)):
		out.append("%s: %s is none of its values. %s" % [where, choice, _can_be(aspect)])

func _words(aspect: String) -> Array:
	return Catalog.choices(aspect, _game, GameCharacter.library()).map(func(choice: Dictionary) -> Variant: return choice["value"])

func _can_be(aspect: String) -> String:
	var entry := Catalog.entry(aspect)
	match entry["kind"]:
		Catalog.NUMBER: return "From %d to %d." % [entry["low"], entry["high"]]
		Catalog.SWITCH: return "true or false."
		Catalog.SET: return "A set of %s, {} for none. Such as %s." % [_said(entry["fields"]), JSON.stringify(_words(aspect))]
	return "One of: %s%s%s." % [_said(_words(aspect)), ", or any of the 64 colors" if entry["kind"] == Catalog.COLOR else "",
		"; or a set of %s" % _said(entry["fields"]) if entry.has("fields") else ""]

## Whether a value of a set (of hair, a beard, glasses, a mask) can be this.
static func _fits(field: String, value: Variant) -> bool:
	if field in FacialHairSettings.PARTS:
		return value in FacialHairSettings.CHOICES
	if HairSettings.CHOICES.has(field):
		return value in HairSettings.CHOICES[field]
	match field:
		"mustache_shape": return value in FacialHairSettings.MUSTACHE_SHAPES
		"beard_hang": return value >= 0 and value <= FacialHairSettings.HANG_MAX
		"beard_tip": return value >= 0 and value <= FacialHairSettings.TIP_MAX
		"glasses": return value in GlassesSettings.STYLES
		"glasses_thickness": return value in GlassesSettings.THICKNESSES
		"glasses_lenses": return value in GlassesSettings.LENSES
		"mask": return value in MaskSettings.STYLES
		"hair_tie", "glasses_frame", "glasses_lens", "mask_color": return GameColors.has(value)
	return true                                       # a mask's own texture or palette, by name
