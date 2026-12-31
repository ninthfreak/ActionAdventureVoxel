@tool
class_name ObjectClips
extends RefCounted

## An object's keyed clips (owner, 2026-12; SPEC.md section 7.10): a clip is a name the game plays it by, a length in
## seconds, whether it loops, and keys over time for some of the object's moving pieces: each key a time and a value,
## the value the piece's own (degrees for a hinge or a spin, the figure's units for a slide; ObjectShape.own_move).
## Between two keys a piece moves at a steady speed (one way to do it: a wheel turns evenly, and that is the most an
## object's piece needs); before its first key and after its last it stays there; a piece with no keys in a clip is not
## moved by it. A hinge's or a slide's value is kept between its ends when it is played; a spin's is not (a wheel turns
## round and round: a key of 360 is a whole turn), within SPIN_REACH.
##
## One of an object's clips can run by itself ("runs"; it loops then): the game starts it when it puts the object in the
## world (Running).
##
## Kept in the object as "clips": [{"name", "length", "loop", "runs", "keys": {piece name: [[time, value], ...]}}], each
## piece's keys in time order, never two at one time. In the .glb each clip is an animation of that name, the pieces it
## keys moved on their nodes (ObjectGlb), written out FPS frames a second, so that a turn of more than half round
## between two keys turns the long way, as it was keyed (Godot's turns go the short way).

const CLIP_NAME := "Clip"
const NEW_LENGTH := 2.0               ## a new clip's length, in seconds
const MIN_LENGTH := 0.1
const MAX_LENGTH := 60.0
const TIME_STEP := 0.1                ## keys, the playhead and a clip's length go by this many seconds
const FPS := 30.0                     ## frames a second a clip is written out at
const SPIN_REACH := 3600.0            ## a spin's key is within ten turns of rest, either way
## What a clip's name may not hold, besides a piece's (ObjectShape.NOT_IN_NAME): Godot's animation names will not.
const NOT_IN_CLIP_NAME: Array[String] = [",", "[", "]"]


## A clip as the file keeps it, whatever was read: every field of its type, the length within its limits, each piece's
## keys in time order within the clip, one at a time (the last read is kept), every number finite.
static func clean_clip(raw: Dictionary) -> Dictionary:
	var length := clampf(_snap_time(_number(raw.get("length"), NEW_LENGTH)), MIN_LENGTH, MAX_LENGTH)
	var keys := {}
	var raw_keys: Variant = raw.get("keys", {})
	if raw_keys is Dictionary:
		for piece in (raw_keys as Dictionary).keys():
			var list: Variant = raw_keys[piece]
			if not (list is Array):
				continue
			var track: Array = []
			for k in list:
				if not (k is Array) or (k as Array).size() < 2:
					continue
				var t: float = _snap_time(_number(k[0], -1.0))
				if t < 0.0 or t > length + 0.0001:
					continue
				_put(track, minf(t, length), _number(k[1], 0.0))
			if not track.is_empty():
				keys[String(piece)] = track
	return {"name": clean_name(String(raw.get("name", CLIP_NAME))), "length": length,
		"loop": bool(raw.get("loop", false)) or bool(raw.get("runs", false)), "runs": bool(raw.get("runs", false)),
		"keys": keys}


static func _number(v: Variant, fallback: float) -> float:
	return float(v) if (v is float or v is int) and is_finite(float(v)) else fallback


## A time on the clip's grid (TIME_STEP), kept to three places.
static func _snap_time(t: float) -> float:
	return snappedf(snappedf(t, TIME_STEP), 0.001)


## A name a clip may have: a piece's rules (ObjectShape.clean_name) and none of NOT_IN_CLIP_NAME; "Clip" for none.
static func clean_name(raw: String) -> String:
	var out := raw
	for c in NOT_IN_CLIP_NAME:
		out = out.replace(c, "")
	return ObjectShape.clean_name(out, CLIP_NAME)


## The number of the clip of this name (-1: none).
static func clip_index(it: GarmentItem, name: String) -> int:
	for i in it.clips.size():
		if String(it.clips[i]["name"]) == name:
			return i
	return -1


## A free name for a new clip ("Clip", "Clip 2", ...), or base's.
static func free_name(it: GarmentItem, base: String = CLIP_NAME) -> String:
	var first := clean_name(base)
	var name := first
	var n := 2
	while clip_index(it, name) >= 0:
		name = "%s %d" % [first, n]
		n += 1
	return name


## A new clip: NEW_LENGTH long, not looping, no keys.
static func make(name: String) -> Dictionary:
	return clean_clip({"name": name})


## Set an object's clips right, whatever a file held: names unique, and only keys for pieces it has.
static func tidy(it: GarmentItem) -> void:
	var taken := {}
	for clip in it.clips:
		var name := clean_name(String(clip["name"]))
		var n := 2
		var base := name
		while taken.has(name):
			name = "%s %d" % [base, n]
			n += 1
		taken[name] = true
		clip["name"] = name
		var keys: Dictionary = clip["keys"]
		for piece in keys.keys():
			if ObjectShape.piece_index(it, String(piece)) < 0:
				keys.erase(piece)


## A piece renamed: its keys in every clip follow.
static func rename_piece(it: GarmentItem, old: String, name: String) -> void:
	for clip in it.clips:
		var keys: Dictionary = clip["keys"]
		if keys.has(old):
			keys[name] = keys[old]
			keys.erase(old)


## A piece deleted: its keys go from every clip.
static func drop_piece(it: GarmentItem, name: String) -> void:
	for clip in it.clips:
		(clip["keys"] as Dictionary).erase(name)


# ------------------------------------------------------------------------------------------------- keys ---

## A value as a piece may have it in a clip: between its ends for a hinge or a slide, within SPIN_REACH for a spin.
static func clamp_value(piece: Dictionary, value: float) -> float:
	if String(piece.get("motion", "")) == ObjectShape.SPIN:
		return clampf(value, -SPIN_REACH, SPIN_REACH)
	return clampf(value, float(piece.get("low", 0.0)), float(piece.get("high", 0.0)))


## Put a key at a time in a track (in time order), or set the one there.
static func _put(track: Array, t: float, value: float) -> void:
	for i in track.size():
		var at := float(track[i][0])
		if absf(at - t) < 0.0001:
			track[i] = [at, value]
			return
		if at > t:
			track.insert(i, [t, value])
			return
	track.append([t, value])


## Key a piece at a time in a clip (on the grid, within the clip): a new key, or the one there set.
static func set_key(clip: Dictionary, piece: String, t: float, value: float) -> void:
	var keys: Dictionary = clip["keys"]
	if not keys.has(piece):
		keys[piece] = []
	_put(keys[piece], clampf(_snap_time(t), 0.0, float(clip["length"])), value)


## The key of a piece at a time (-1: none), by its number in the piece's track.
static func key_at(clip: Dictionary, piece: String, t: float) -> int:
	var track: Array = (clip["keys"] as Dictionary).get(piece, [])
	for i in track.size():
		if absf(float(track[i][0]) - t) < 0.0001:
			return i
	return -1


## Take a piece's key at a time out of a clip; a piece left with none has no track.
static func remove_key(clip: Dictionary, piece: String, t: float) -> bool:
	var i := key_at(clip, piece, t)
	if i < 0:
		return false
	var keys: Dictionary = clip["keys"]
	(keys[piece] as Array).remove_at(i)
	if (keys[piece] as Array).is_empty():
		keys.erase(piece)
	return true


## Move a piece's key from one time to another (on the grid, within the clip); one already there is replaced.
## Returns the time it is at.
static func move_key(clip: Dictionary, piece: String, from: float, to: float) -> float:
	var i := key_at(clip, piece, from)
	if i < 0:
		return from
	var at := clampf(_snap_time(to), 0.0, float(clip["length"]))
	var value := float(clip["keys"][piece][i][1])
	(clip["keys"][piece] as Array).remove_at(i)
	_put(clip["keys"][piece], at, value)
	return at


## A clip's new length (on the grid, within the limits); keys after its end go.
static func set_length(clip: Dictionary, length: float) -> void:
	var to := clampf(_snap_time(length), MIN_LENGTH, MAX_LENGTH)
	clip["length"] = to
	var keys: Dictionary = clip["keys"]
	for piece in keys.keys():
		var track: Array = keys[piece]
		for i in range(track.size() - 1, -1, -1):
			if float(track[i][0]) > to + 0.0001:
				track.remove_at(i)
		if track.is_empty():
			keys.erase(piece)


## Every time a clip has a key at, in order (each once).
static func key_times(clip: Dictionary) -> Array:
	var seen := {}
	for track in (clip["keys"] as Dictionary).values():
		for k in track:
			seen[snappedf(float(k[0]), 0.001)] = true
	var out := seen.keys()
	out.sort()
	return out


# ------------------------------------------------------------------------------------------------ playing ---

## A piece's value at a time in a clip, as keyed (not clamped): steady between two keys, held before the first and
## after the last; 0 for a piece with no keys.
static func keyed_value(clip: Dictionary, piece: String, t: float) -> float:
	var track: Array = (clip["keys"] as Dictionary).get(piece, [])
	if track.is_empty():
		return 0.0
	if t <= float(track[0][0]):
		return float(track[0][1])
	for i in range(1, track.size()):
		var t1 := float(track[i][0])
		if t <= t1:
			var t0 := float(track[i - 1][0])
			var v0 := float(track[i - 1][1])
			var v1 := float(track[i][1])
			return v0 if t1 - t0 < 1e-9 else lerpf(v0, v1, (t - t0) / (t1 - t0))
	return float(track[-1][1])


## Every piece the clip keys at its value at a time, as played (ObjectShape.moved takes it): name -> value.
static func values_at(it: GarmentItem, clip: Dictionary, t: float) -> Dictionary:
	var out := {}
	for piece in (clip["keys"] as Dictionary).keys():
		var i := ObjectShape.piece_index(it, String(piece))
		if i >= 0:
			out[String(piece)] = clamp_value(it.pieces[i], keyed_value(clip, String(piece), t))
	return out


## The pieces a clip moves, each after what it sits on.
static func pieces_moved(it: GarmentItem, clip: Dictionary) -> Array:
	var out: Array = []
	var keys: Dictionary = clip["keys"]
	for entry in ObjectShape.piece_tree(it):
		if keys.has(String(entry[0])):
			out.append(String(entry[0]))
	return out


## The times a clip is written out at: every frame (FPS a second), its end, and every key.
static func frame_times(clip: Dictionary) -> Array:
	var length := float(clip["length"])
	var seen := {}
	var n := ceili(length * FPS - 0.0001)
	for k in n + 1:
		seen[snappedf(minf(float(k) / FPS, length), 0.000001)] = true
	for t in key_times(clip):
		seen[float(t)] = true
	var out := seen.keys()
	out.sort()
	return out


## A clip as Godot has it, for the object's scene (ObjectGlb.scene_of; its node paths from the object's own node,
## ObjectGlb.piece_paths): a turn track for each hinge or spin it keys, a place track for each slide, written out at
## frame_times, steady between them. Loops if the clip does.
static func animation_of(it: GarmentItem, clip: Dictionary) -> Animation:
	var anim := Animation.new()
	anim.length = float(clip["length"])
	anim.loop_mode = Animation.LOOP_LINEAR if bool(clip["loop"]) else Animation.LOOP_NONE
	var paths := ObjectGlb.piece_paths(it)
	var times := frame_times(clip)
	for name in pieces_moved(it, clip):
		var piece: Dictionary = it.pieces[ObjectShape.piece_index(it, name)]
		var on := String(piece["on"])
		var at := Vector3.ZERO if on.is_empty() else ObjectShape.pivot_of(it.pieces[ObjectShape.piece_index(it, on)])
		var rest := ObjectGlb.to_godot(ObjectShape.pivot_of(piece) - at)
		var way := ObjectGlb.to_godot(ObjectShape.axis_way(piece)) / FigureAxes.UNIT
		var slide := String(piece["motion"]) == ObjectShape.SLIDE
		var track := anim.add_track(Animation.TYPE_POSITION_3D if slide else Animation.TYPE_ROTATION_3D)
		anim.track_set_path(track, NodePath(String(paths[name])))
		anim.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
		for t in times:
			var v := clamp_value(piece, keyed_value(clip, name, float(t)))
			if slide:
				anim.position_track_insert_key(track, float(t), rest + way * v * FigureAxes.UNIT)
			else:
				anim.rotation_track_insert_key(track, float(t), Quaternion(way, deg_to_rad(v)))
	return anim


## What the .json says of each clip: its name, length in seconds, whether it loops, whether it runs by itself (Running), and the pieces
## it moves.
static func facts_of(it: GarmentItem) -> Array:
	var out: Array = []
	for clip in it.clips:
		out.append({"name": String(clip["name"]), "length": float(clip["length"]), "loop": bool(clip["loop"]), "runs": bool(clip["runs"]),
			"pieces": pieces_moved(it, clip)})
	return out
