extends SceneTree
## Checks what Claude can do to the policies, archetypes and facts of the shared game file (scripts/people_link.gd), with the
## editor saving the same file meanwhile (GameFile.save_to is how it saves). From this project's folder:
##
##   godot --headless --path . --script res://tools/people_test.gd
##
## With "-- <a .chargame>" it also tries a copy of that file.

const FOLDER := "user://people_test"

class World:
	extends Node
	var current_path := ""

var _failed := 0
var _file := ""
var _world := World.new()
var _link := PeopleLink.new()

func _init() -> void:
	_run.call_deferred()

func _expect(ok: bool, what: String, more: Variant = "") -> void:
	print("  ok      " if ok else "  FAILED  ", what, "" if ok else "  %s" % [more])
	if not ok:
		_failed += 1

func _run() -> void:
	_file = ProjectSettings.globalize_path(FOLDER + "/Test game.chargame")
	_clean()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_link.world = _world
	_expect(not _ask("list_people")["ok"], "without a map of a game file there is nothing to work on")
	_expect(GameFile.create_default().save_to(_file) == "", "the editor makes a game file")
	_world.current_path = GamePackage.path_of(_file, "homes")
	_check_changes()
	_check_mistakes()
	_check_saving()
	_check_clash()
	_check_old()
	if OS.get_cmdline_user_args():
		_check_real(OS.get_cmdline_user_args()[0])
	_clean()
	_world.free()
	print("people: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _clean() -> void:
	for folder in [FOLDER + "/backups", FOLDER]:
		for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)

## There and back through JSON, as from the bridge: its numbers are all floats.
func _ask(tool: String, args: Dictionary = {}) -> Dictionary:
	return _link.answer_to(tool, JSON.parse_string(JSON.stringify(args)))

func _on_disk() -> GameFile:
	return GameFile.load_from(_file)

## As the editor: open it, change it, save it.
func _editor_saves(change: Callable) -> void:
	var editor := _on_disk()
	change.call(editor)
	var why := editor.save_to()
	_expect(why == "", "(the editor saves)", why)

func _entries() -> Dictionary:
	return GamePackage._entries(_file, func(_entry: String) -> bool: return true)["files"]

func _check_changes() -> void:
	var facts := _ask("set_facts", {"facts": [
		{"id": "region", "name": "Region", "values": [{"id": "red_land", "name": "Red land", "common": 4}]},
		{"id": "city", "name": "City", "in": "region", "values": [{"id": "coco", "name": "Coco", "in": "red_land", "common": 4}]},
		{"id": "job", "name": "Job", "values": [{"id": "oil", "name": "Oil", "common": 4}, {"id": "food", "name": "Food", "common": 1}]}]})
	_expect(facts["ok"], "facts are set", facts["text"])
	var made := _ask("set_policy", {"link_to": "villager", "values": {"name": "Oil workers", "target": {"facts": {"job": ["oil"]}},
		"people": {"hair_color": [["black", 4]], "body_build": {"from": 60, "to": 100}},
		"kit": [{"slot": "clothes", "choices": [[[{"item": "tunic", "palettes": ["default"]}, {"item": "trousers"}], 4]]}],
		"limits": [{"aspect": "glasses", "not": ["round"], "times": 0.33}]}})
	_expect(made["ok"] and "oil_workers" in made["text"] and "Not saved yet" in made["text"], "a policy is made, and it says it is not saved", made["text"])
	_expect(_link._game.archetype("villager")["links"][0]["policy"] == "oil_workers", "and is at the top of an archetype")
	var rolled := _ask("roll_people", {"id": "villager", "count": 200, "facts": {"job": "oil"}})
	_expect("hair_color [oil_workers]: black 100%" in rolled["text"], "people are rolled by it", rolled["text"])
	_expect("hair_color [oil_workers]" not in _ask("roll_people", {"id": "villager", "facts": {"job": "food"}})["text"], "but not those it is not for")
	_ask("set_policy", {"id": "oil_workers", "values": {"people": {"body_build": null, "eye_color": [["blue", 4]]}}})
	var people := _link._game.policy("oil_workers").people
	_expect(people.keys() == ["hair_color", "eye_color"], "only the aspects given change", people)
	_expect(_link._game.policy("oil_workers").kit.size() == 1, "and the other parts stay")
	_expect(_ask("set_archetype", {"name": "Guard", "policies": ["oil_workers", {"policy": "everyone", "off": true}]})["ok"]
		and _link._game.archetype("guard")["links"] == [{"policy": "oil_workers"}, {"policy": "everyone", "off": true}], "an archetype is made")
	for about in ["people", "values", "items"]:
		_expect(_ask("list_people", {"about": about})["ok"], "%s are listed" % about)
	_expect("oil" in _ask("get_policy", {"id": "oil_workers"})["text"], "a policy is read")
	_expect(not _on_disk().policies.has("oil_workers"), "nothing is in the file yet")

func _check_mistakes() -> void:
	var before := SharedPeople.text(_link._game.people())
	for wrong: Array in [
			["no name", {"people": {}}],
			["a part there is not", {"name": "x", "hats": []}],
			["an aspect there is not", {"name": "x", "people": {"wings": [["big", 4]]}}],
			["a color there is not", {"name": "x", "people": {"hair_color": [["plaid", 4]]}}],
			["a number out of range", {"name": "x", "people": {"body_type": {"from": 0, "to": 150}}}],
			["a range the wrong way round", {"name": "x", "people": {"body_type": {"from": 60, "to": 40}}}],
			["another how common", {"name": "x", "people": {"hair_color": [["black", 5]]}}],
			["a beard there is not", {"name": "x", "people": {"facial_hair": [[{"mustache": "huge"}, 4]]}}],
			["an item there is not", {"name": "x", "kit": [{"slot": "hat", "choices": [[[{"item": "crown_of_cheese"}], 4]]}]}],
			["a palette it has not", {"name": "x", "kit": [{"slot": "legs", "choices": [[[{"item": "trousers", "palettes": ["plaid"]}], 4]]}]}],
			["a place there is not", {"name": "x", "kit": [{"slot": "hat", "at": "nose", "choices": [[[], 4]]}]}],
			["a job there is not", {"name": "x", "target": {"facts": {"job": ["wizard"]}}}],
			["a target asking too late", {"name": "x", "target": {"when": {"hair_color": ["black"]}}, "people": {"body_build": {"from": 0, "to": 9}}}],
			["a limit of no kind", {"name": "x", "limits": [{"aspect": "hair", "never": ["Bun"]}]}],
			["a limit with another times", {"name": "x", "limits": [{"items": ["tunic"], "times": 0.5}]}],
			["a palette nothing has", {"name": "x", "palettes": ["plaid"]}]]:
		var said := _ask("set_policy", {"values": wrong[1]})
		_expect(not said["ok"] and "Nothing was changed" in said["text"], "refused: " + wrong[0], said["text"])
	_expect(not _ask("set_policy", {"id": "nobody", "values": {"name": "x"}})["ok"], "refused: a policy there is not")
	_expect(not _ask("set_archetype", {"id": "guard", "policies": ["nobody"]})["ok"], "refused: an archetype of it")
	_expect(not _ask("set_facts", {"facts": [{"id": "city", "in": "region", "values": []}]})["ok"], "refused: a city in no region")
	_expect(not _ask("delete_people", {"what": "policy", "id": "nobody"})["ok"], "refused: deleting what is not there")
	_expect(SharedPeople.text(_link._game.people()) == before, "and nothing has changed by any of it")
	for id in _link._game.policy_ids():               # the editor's own are all in order
		_expect(_link._problems(_link._game.policy(id)).is_empty(), "%s is in order" % id, _link._problems(_link._game.policy(id)))

func _check_saving() -> void:
	_editor_saves(func(editor: GameFile) -> void:
		editor.add_policy(CharacterPolicy.from_json("bald", {"name": "Bald", "people": {"hair": [["Bald", 4]]}}))
		editor.policy("everyone").name = "All of them")
	var was := _entries()
	var read: String = _ask("list_people")["text"]
	_expect("Taken in" in read and "All of them" in read and "oil_workers" in read, "what the editor saved comes in beside ours", read)
	var saved := _ask("save_people")
	_expect(saved["ok"] and "Not saved yet" not in saved["text"], "it is saved", saved["text"])
	var file := _on_disk()
	_expect(file.policies.has("oil_workers") and file.policies.has("bald") and file.policy("everyone").name == "All of them"
		and file.archetypes.has("guard") and PersonRoll.values_of(file.facts, "city") == ["coco"], "both sides' changes are in the file")
	var now := _entries()
	was.erase(GameFile.PEOPLE_JSON)
	now.erase(GameFile.PEOPLE_JSON)
	_expect(was == now, "and everything else is as it was, byte for byte")
	_expect(DirAccess.get_files_at(FOLDER + "/backups").size() == 1, "there is a backup from before")
	var people: PackedByteArray = _entries()[GameFile.PEOPLE_JSON]
	_expect(GamePackage.save_map(GamePackage.path_of(_file, "homes"), "Homes", {"shape_palette": [], "mat_palette": [], "chunks": {}, "mats": {}}) == "" and _entries()[GameFile.PEOPLE_JSON] == people,
		"saving a map leaves them as they are")
	_ask("delete_people", {"what": "policy", "id": "bald"})
	_expect(not _link._game.policies.has("bald"), "a policy is deleted")
	_ask("drop_people_changes")
	_expect(_link._game.policies.has("bald"), "and is back once the changes are dropped")
	_ask("delete_people", {"what": "archetype", "id": "guard"})
	_expect(_ask("save_people")["ok"] and not _on_disk().archetypes.has("guard"), "what is deleted here is gone from the file")

func _check_clash() -> void:
	for keep: String in ["mine", "file"]:
		_ask("set_policy", {"id": "bald", "values": {"name": "Bald in the game " + keep}})
		_editor_saves(func(editor: GameFile) -> void: editor.policy("bald").name = "Bald in the editor " + keep)
		var said := _ask("save_people")
		_expect(not said["ok"] and "Ask the person" in said["text"] and _on_disk().policy("bald").name == "Bald in the editor " + keep,
			"both changed one policy: nothing is saved, and it asks", said["text"])
		var mark: String = _link._game.clashes[0]["mark"]
		_expect(mark in said["text"], "with the mark to answer by")
		_expect(not _ask("save_people", {"answers": {mark: "both"}})["ok"], "another answer is refused")
		said = _ask("save_people", {"answers": {mark: keep}})
		_expect(said["ok"] and _on_disk().policy("bald").name == "Bald in the %s %s" % ["game" if keep == "mine" else "editor", keep],
			"answered \"%s\", that one is kept" % keep, said["text"])

## A file of an editor before version 69: no people.json, the policies in game.json.
func _check_old() -> void:
	var files := _entries()
	var game: Dictionary = JSON.parse_string(files["game.json"].get_string_from_utf8())
	game.merge(JSON.parse_string(files[GameFile.PEOPLE_JSON].get_string_from_utf8()), false)
	game["version"] = 68
	files["game.json"] = JSON.stringify(game).to_utf8_buffer()
	files.erase(GameFile.PEOPLE_JSON)
	GamePackage._write(_file, files)
	_expect("oil_workers" in _ask("list_people")["text"], "an older editor's file can be read")
	var said := _ask("set_policy", {"id": "bald", "values": {"name": "x"}})
	_expect(not said["ok"] and "save it once" in said["text"], "but not changed, and it says what to do", said["text"])
	_editor_saves(func(_editor: GameFile) -> void: pass)
	_expect(_ask("set_policy", {"id": "bald", "values": {"name": "x"}})["ok"], "until the editor has saved it")

func _check_real(path: String) -> void:
	_expect(DirAccess.copy_absolute(path, _file) == OK, "a copy of %s" % path.get_file())
	_link = PeopleLink.new()
	_link.world = _world
	var from := Time.get_ticks_msec()
	_expect(_ask("list_people")["ok"], "is read")
	print("  read in %d ms" % (Time.get_ticks_msec() - from))
	if not _link._shared[_link._game.on_disk]:
		_editor_saves(func(_editor: GameFile) -> void: pass)
	var was := _entries()
	from = Time.get_ticks_msec()
	var said := _ask("set_policy", {"id": "everyone", "values": {"people": {"glasses": [["none", 4]]}}})
	_expect(said["ok"], "a policy is changed", said["text"])
	said = _ask("save_people")
	_expect(said["ok"] and _on_disk().policy("everyone").people["glasses"] == [["none", 4]], "and saved", said["text"])
	print("  changed and saved in %d ms" % (Time.get_ticks_msec() - from))
	var now := _entries()
	_expect(was.keys().all(func(entry: String) -> bool: return entry == GameFile.PEOPLE_JSON or now.get(entry) == was[entry]), "the maps and all else as they were")
	from = Time.get_ticks_msec()
	_ask("roll_people", {"id": "villager", "count": 500})
	print("  500 people rolled in %d ms" % (Time.get_ticks_msec() - from))
