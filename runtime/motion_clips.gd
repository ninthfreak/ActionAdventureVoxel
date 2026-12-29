@tool
class_name MotionClips
extends RefCounted

## Animation clips kept as files, beside the clips keyed in code (Animations). The editor's Animations tab makes them
## from motion files; the game plays one by its id as it plays a keyed clip: Animations.clip, Animations.sample and
## RigAnimator know both kinds.
##
## A game's clips are in its game file (GameFile.clips; in the .chargame, animations/<id>.json), one file a clip, and
## the clips played are those of the game file in use (use(): GameCharacter and the editor call it). The id is the
## file's name and is what the game plays; it is made when the clip is brought in and does not change after. The
## label is what the editor shows.
##
## A keyed clip is a few poses with a smooth curve through them. A clip from a file has a key for every moment it was
## recorded at (30 a second), and keeps each part's turn whole (a quaternion), not as three angles: recorded motion
## passes through turns where three angles run together (a knee at a right angle), and a blend between two keys of
## angles can spin a limb a whole turn. Between two keys every part turns the short way from one to the other.
##
## The file:
##   {"format": 1, "label": "Walking", "from": "walking.dae", "loop": true, "travels": true, "turned": 0, "rate": 30,
##    "parts": ["pelvis", ...],
##    "turns": [[x, y, z, w,  x, y, z, w, ...], ...],      one row for each key, four numbers for each part
##    "ground": [[share, foot, lift], ...],                one for each key (LowpolyPose, "on the ground")
##    "moves": "left arm",                                 if not the upper body: what it moves when it is played
##                                                        over another clip (RigAnimator.MOVES)
##    "moments": [[0.4, "hit"], ...]}                      if it has any: seconds in, and the name the game hears
##                                                        (RigAnimator.moment; footsteps are worked out, not listed)
## A turn is a part's own, under its parent, in Godot space: what Basis.from_euler gives for a pose's angles. A part
## the file does not name is not turned. "turned" is how far the whole clip has been turned about the upright from
## how its motion file had it (degrees, + to the figure's left; turned()).
##
## In memory (what clip() returns, and Animations.clip for a file's id): the same, with "length" in seconds, "turns" as
## an Array of Arrays of Quaternion, "ground" as an Array of Vector3, and "file": true.

const FORMAT := 1
## keys a second, when a file does not say
const RATE := 30.0
const GROUND := LowpolyPose.GROUND

## the game file whose clips are played, and written to (null: none)
static var _game: GameFile = null
static var _clips: Dictionary = {}
static var _read := false
static var _last_error := ""


static func last_error() -> String:
	return _last_error


## The ids of the clips in the folder, in order.
static func names() -> Array[String]:
	_ensure()
	var out: Array[String] = []
	for id in _clips.keys():
		out.append(String(id))
	out.sort()
	return out


## A clip by its id ({} if there is none).
static func clip(id: String) -> Dictionary:
	_ensure()
	return _clips.get(id, {})


static func has(id: String) -> bool:
	_ensure()
	return _clips.has(id)


## Play the clips of this game file (null: none). Read when first asked for.
static func use(game: GameFile) -> void:
	if game == _game and _read:
		return
	_game = game
	read_again()


static func in_use() -> GameFile:
	return _game


## Read the clips again (after one was written or removed). Not called reload: a script has a reload of its own,
## which MotionClips.reload() from outside would call instead.
static func read_again() -> void:
	_read = false
	_clips = {}


static func _ensure() -> void:
	if _read:
		return
	_read = true
	_clips = {}
	if _game == null:
		return
	for id in _game.clips.keys():
		var parsed: Variant = JSON.parse_string(String(_game.clips[id]))
		var c := from_data(parsed) if parsed is Dictionary else {}
		if c.is_empty():
			push_error("animation clip %s: %s" % [id, _last_error if parsed is Dictionary else "not a JSON object"])
			continue
		_clips[String(id)] = c


## A clip from a file, as clip() gives it; {} if the file is not a clip (last_error says why).
static func read_file(path: String) -> Dictionary:
	_last_error = ""
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		_last_error = "not found or empty"
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		_last_error = "not a JSON object"
		return {}
	return from_data(parsed)


## The clip a file's contents describe; {} if they do not (last_error says why).
static func from_data(data: Dictionary) -> Dictionary:
	_last_error = ""
	if int(data.get("format", 0)) != FORMAT:
		_last_error = "format %s is not one this version reads (%d)" % [str(data.get("format", "?")), FORMAT]
		return {}
	var parts: Array[String] = []
	for p in data.get("parts", []):
		var part := String(p)
		if not (part in LowpolyLibrary.PARTS) or part.begins_with("clavicle_") or part in parts:
			_last_error = "'%s' is not a part a clip can turn, or is named twice" % part
			return {}
		parts.append(part)
	var rows: Array = data.get("turns", [])
	var stands: Array = data.get("ground", [])
	var rate := float(data.get("rate", RATE))
	if parts.is_empty() or rows.is_empty() or stands.size() != rows.size() or rate <= 0.0:
		_last_error = "no parts, no keys, a key without how it stands, or no rate"
		return {}
	var turns: Array = []
	var ground: Array = []
	for k in rows.size():
		var row: Array = rows[k]
		var how: Array = stands[k]
		if row.size() != 4 * parts.size() or how.size() != 3:
			_last_error = "key %d does not have four numbers for each part and three for how it stands" % k
			return {}
		var key: Array = []
		for i in parts.size():
			var q := Quaternion(float(row[4 * i]), float(row[4 * i + 1]), float(row[4 * i + 2]), float(row[4 * i + 3]))
			if q.length_squared() < 1e-6:
				_last_error = "key %d has a turn of no length" % k
				return {}
			key.append(q.normalized())
		turns.append(key)
		ground.append(Vector3(float(how[0]), float(how[1]), float(how[2])))
	var loop := bool(data.get("loop", true))
	var out := make(String(data.get("label", "")), parts, turns, ground, loop, bool(data.get("travels", false)), rate,
		String(data.get("from", "")))
	out["turned"] = float(data.get("turned", 0.0))
	if data.has("moves"):
		if not RigAnimator.MOVES.has(data["moves"]):
			_last_error = "'%s' is not something a clip moves over another" % str(data["moves"])
			return {}
		if data["moves"] != RigAnimator.UPPER:
			out["moves"] = String(data["moves"])
	var moments: Array = []
	for m in data.get("moments", []):
		if not (m is Array and m.size() == 2 and (m[0] is float or m[0] is int) and m[1] is String and not m[1].is_empty()):
			_last_error = "a moment is not a time and a name"
			return {}
		moments.append([float(m[0]), String(m[1])])
	if not moments.is_empty():
		out["moments"] = moments
	return out


## A clip in memory. turns: for each key, a Quaternion for each of `parts`; ground: for each key, how it stands.
static func make(label: String, parts: Array[String], turns: Array, ground: Array, loop: bool, travels: bool,
		rate: float = RATE, from: String = "") -> Dictionary:
	var n := turns.size()
	return {"file": true, "label": label, "from": from, "loop": loop, "travels": travels, "turned": 0.0, "rate": rate,
		"parts": parts, "turns": turns, "ground": ground, "length": length_of(n, loop, rate)}


## A looping clip runs from its last key back into its first, one more step; one that does not ends on its last key.
static func length_of(keys: int, loop: bool, rate: float) -> float:
	return (keys if loop else maxi(keys - 1, 1)) / rate


## Put a clip in the game file in use, as <id>: it is unsaved until the game file is saved. "" when it is there, or
## what went wrong.
static func write(id: String, c: Dictionary) -> String:
	if not valid_id(id):
		return "'%s' cannot be a clip's id (small letters, digits and _ only)" % id
	if _game == null:
		return "there is no game file to keep it in"
	_game.clips[id] = to_text(c)
	_game.mark_dirty()
	read_again()
	return ""


## Take a clip out of the game file in use. "" when it is gone, or what went wrong.
static func remove(id: String) -> String:
	if _game == null or not _game.clips.has(id):
		return "there is no clip '%s'" % id
	_game.clips.erase(id)
	_game.mark_dirty()
	read_again()
	return ""


## A clip as its file's text: a key to a line, so that a change to one clip reads as one in a diff.
static func to_text(c: Dictionary) -> String:
	var parts: Array = c["parts"]
	var names: PackedStringArray = []
	for p in parts:
		names.append(JSON.stringify(String(p)))
	var rows: PackedStringArray = []
	for key in (c["turns"] as Array):
		var numbers: PackedStringArray = []
		for q in (key as Array):
			var t: Quaternion = q
			for x in [t.x, t.y, t.z, t.w]:
				numbers.append(_number(x, 5))
		rows.append("  [" + ", ".join(numbers) + "]")
	var stands: PackedStringArray = []
	for g in (c["ground"] as Array):
		var v: Vector3 = g
		stands.append("  [%s, %s, %s]" % [_number(v.x, 4), _number(v.y, 4), _number(v.z, 4)])
	var lines: PackedStringArray = [
		"{",
		" \"format\": %d," % FORMAT,
		" \"label\": %s," % JSON.stringify(String(c.get("label", ""))),
		" \"from\": %s," % JSON.stringify(String(c.get("from", ""))),
		" \"loop\": %s," % ("true" if bool(c.get("loop", true)) else "false"),
		" \"travels\": %s," % ("true" if bool(c.get("travels", false)) else "false"),
		" \"turned\": %s," % _number(float(c.get("turned", 0.0)), 3),
		" \"rate\": %s," % _number(float(c.get("rate", RATE)), 4),
		" \"parts\": [%s]," % ", ".join(names),
		" \"turns\": [",
		",\n".join(rows),
		" ],",
		" \"ground\": [",
		",\n".join(stands),
		" ]",
	]
	if c.get("moves", RigAnimator.UPPER) != RigAnimator.UPPER:
		lines[-1] += ","
		lines.append(" \"moves\": %s" % JSON.stringify(String(c["moves"])))
	var moments: PackedStringArray = []
	for m: Array in c.get("moments", []):
		moments.append("[%s, %s]" % [_number(float(m[0]), 3), JSON.stringify(String(m[1]))])
	if not moments.is_empty():
		lines[-1] += ","
		lines.append(" \"moments\": [%s]" % ", ".join(moments))
	lines.append("}")
	return "\n".join(lines) + "\n"


## What a person sets of a clip (the Animations tab), and a clip with it set so again: what undo goes by.
static func settings(c: Dictionary) -> Dictionary:
	return {"label": String(c["label"]), "loop": bool(c["loop"]), "turned": float(c.get("turned", 0.0)),
		"moves": String(c.get("moves", RigAnimator.UPPER)), "moments": (c.get("moments", []) as Array).duplicate(true)}


static func with_settings(c: Dictionary, s: Dictionary) -> Dictionary:
	var by := float(s.get("turned", c.get("turned", 0.0))) - float(c.get("turned", 0.0))
	var out := c.duplicate() if absf(by) < 0.002 else turned(c, by)      # (0.001: turned by nothing, but chosen)
	out.merge(s, true)
	out["length"] = length_of((c["turns"] as Array).size(), bool(out["loop"]), float(c["rate"]))
	return out


## Which way the clip's hips face, on average over its keys (degrees: 0 is ahead, + is round to the figure's left).
static func facing(c: Dictionary) -> float:
	var at := (c["parts"] as Array).find("pelvis")
	if at < 0:
		return 0.0
	var sines := 0.0
	var cosines := 0.0
	for key in (c["turns"] as Array):
		var ahead: Vector3 = (key[at] as Quaternion) * Vector3(0, 0, -1)
		var a := atan2(-ahead.x, -ahead.z)
		sines += sin(a)
		cosines += cos(a)
	return rad_to_deg(atan2(sines, cosines))


## The clip turned about the upright by `degrees` (+ to the figure's left). Only the hips' own turn changes: every
## other part turns under its parent, so the whole figure comes round with them, and where its feet stand with it.
static func turned(c: Dictionary, degrees: float) -> Dictionary:
	var out := c.duplicate()
	var at := (c["parts"] as Array).find("pelvis")
	var by := Quaternion(Vector3.UP, deg_to_rad(degrees))
	var turns: Array = []
	for key in (c["turns"] as Array):
		var k: Array = (key as Array).duplicate()
		if at >= 0:
			k[at] = (by * (k[at] as Quaternion)).normalized()
		turns.append(k)
	out["turns"] = turns
	out["turned"] = wrapf(float(c.get("turned", 0.0)) + degrees, -180.0, 180.0)
	return out


## A number with at most `places` after the point, no trailing zeros.
static func _number(x: float, places: int) -> String:
	var s := String.num(x, places)
	return "0" if s == "-0" else s


static func valid_id(id: String) -> bool:
	if id.is_empty():
		return false
	for ch in id:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_"):
			return false
	return true


## An id from a name ("Crouched Sneaking Left.dae" -> "crouched_sneaking_left"): small letters, digits and _.
static func id_from(text: String) -> String:
	var out := ""
	for ch in text.get_basename().to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif not out.is_empty() and not out.ends_with("_"):
			out += "_"
	out = out.trim_suffix("_")
	return out if not out.is_empty() else "clip"


## The pose a clip from a file gives this many seconds in: between two keys, every part turned the short way from
## one to the other, and how it stands moved evenly. A looping clip wraps; one that does not holds its first key
## before its start and its last after its end.
static func sample(c: Dictionary, seconds: float) -> Dictionary:
	var turns: Array = c["turns"]
	var n := turns.size()
	if n == 0:
		return {}
	var at := seconds * float(c["rate"])
	var i := 0
	var j := 0
	var u := 0.0
	if n > 1 and bool(c["loop"]):
		at = fposmod(at, float(n))
		i = mini(int(floor(at)), n - 1)
		j = (i + 1) % n
		u = at - i
	elif n > 1:
		at = clampf(at, 0.0, float(n - 1))
		i = mini(int(floor(at)), n - 2)
		j = i + 1
		u = at - i
	var a: Array = turns[i]
	var b: Array = turns[j]
	var parts: Array = c["parts"]
	var out := {}
	for k in parts.size():
		out[parts[k]] = angles((a[k] as Quaternion).slerp(b[k], u))
	var ground: Array = c["ground"]
	out[GROUND] = (ground[i] as Vector3).lerp(ground[j], u)
	return out


## A pose's angles for a part (degrees) as a turn, and a turn as angles: the game's order (Godot's own, Y X Z).
static func turn(deg: Vector3) -> Quaternion:
	return Basis.from_euler(Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z))).get_rotation_quaternion()


static func angles(q: Quaternion) -> Vector3:
	var e := Basis(q).get_euler()
	return Vector3(rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(e.z))


## A pose part way from a to b (w from 0 to 1): every part turned the short way from its turn in a to its turn in b,
## and how the figure stands moved evenly. A part one of them does not name is not turned in it.
static func blend(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	if w <= 0.0:
		return a.duplicate()
	if w >= 1.0:
		return b.duplicate()
	var keys := {}
	for k in a.keys():
		keys[k] = true
	for k in b.keys():
		keys[k] = true
	var out := {}
	for k in keys.keys():
		var va: Vector3 = a.get(k, Vector3.ZERO)
		var vb: Vector3 = b.get(k, Vector3.ZERO)
		out[k] = va.lerp(vb, w) if String(k) == GROUND else angles(turn(va).slerp(turn(vb), w))
	return out
