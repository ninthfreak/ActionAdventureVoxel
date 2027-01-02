@tool
class_name LowpolyAssembler
extends RefCounted

## A low-poly character, dressed: the garment rules of SPEC.md section 7.3, for polygons, then its face.
##
## It takes a CharacterRequest (body, head, skin tone, the game file, the clothes worn, the features, the eye set and
## lid state, and a mouth); every editor tab and the game build one. Body ids are LowpolyLibrary's: slim, average,
## heavy and short, for each sex.
##
## The rules, as lowpoly/dress.py has them, which this is checked against (tests/test_lowpoly.gd):
##
##   1  bulk 0 recolors the body's own polygons; bulk N lifts them N units off the body
##   2  growth is sideways, so a covered band next to a bare one makes a level hem step
##   3  surfaces that face up or down also grow up or down; nothing goes below the floor
##   4  arms, feet and head are separate pieces, so their bulk may overlap the torso's
##   6  where worn items claim the same region, the one in the highest LAYER shows (GarmentItem.LAYERS:
##      underclothes, clothes, outerwear, armor, over everything; hair and facial hair are under them all). Within
##      one layer the larger bulk shows, then the higher draw order (then whichever is worn first). Whoever shows,
##      the surface stands at the largest bulk worn there: a thin coat over a thick jumper bulges, and nothing under
##      it pokes through. Underclothes are always skin-tight: their bulk counts as 0
##   8  nothing on a leg or foot grows toward the other leg
##
## Ears stay skin: nothing made of regions covers them. Where a lifted polygon meets a neighbor with less bulk, a
## hem polygon closes the step between them, in the lifted polygon's color.
##
## Facial hair (LowpolyFacialHair) is cut out of the head's own polygons before anything is lifted, and claims them
## as a worn item claims a region: stubble and short recolor, medium and long lift by half a step and a step. The
## face (LowpolyFace: eyes, lids, brows, mouth) is drawn last, on the head's flat patches; a mustache longer than
## stubble hides the mouth under it.
##
## Special shapes come last, measured from the figure as dressed: straps (LowpolyShapes) lie on the chest and bend
## with it; the shapes of their own (LowpolyDrawn: a beard, ponytail, bun, horns, pauldrons) follow the head or the
## shoulders; a hood (LowpolyHood) is built after them when raised, so that it stands clear of them; skirts and capes
## are hanging cloth (LowpolyCloth), kept on the figure and laid afresh for every pose, over everything worn and over
## the cloths before them. A skirt's waistband covers the waist as a garment would.
##
## Everything is worked out in full precision (the figure's points64; Vec64), so that it agrees with lowpoly/.
##
## Not built: an old drawn shape (cells) that did not become one of the shapes of their own, and edge style; an item
## that has one is worn without it, and the figure's warnings say so.

## how far one step of bulk stands off the body, in the files' units (24 to the meter): 2 cm (owner, 2026-12: one old
## voxel, 4.2 cm, was "too thick", puffy on sleeves). Hair and facial hair are measured in the same steps.
const BULK_UNIT := 0.48
const FACE_PIECE := "face"

## A character's scale (owner, 2026-12: "just another way to add visual variety to a theoretical crowd of people"):
## the whole figure drawn bigger or smaller, evenly, head and all, by one of five steps of 4%: 92%, 96%, 100%, 104%,
## 108%. Nothing is built differently: the figure is the same, drawn bigger (LowpolyRig), so clothes, hair and
## poses are as they are at 100%, and nothing can come through anything that does not at 100%. A file keeps the
## step, not the size, so a different step here changes every character evenly.
const SCALE_STEP := 0.04
const SCALE_STEPS := 2                     ## steps each way: -2 to 2


## How much bigger a character of this scale step is drawn than its files (1.0 at 0).
static func scale_of(step: int) -> float:
	return 1.0 + SCALE_STEP * clampi(step, -SCALE_STEPS, SCALE_STEPS)


## A scale step in words: "+1 (104%)", "0 (100%)", "-2 (92%)".
static func scale_words(step: int) -> String:
	return "%s%d (%d%%)" % ["+" if step > 0 else "", step, roundi(100.0 * scale_of(step))]


static func assemble(library: LowpolyLibrary, req: CharacterRequest) -> LowpolyFigure:
	var dressed := dress(library, req)
	return null if dressed.is_empty() else face_on(library, dressed, req, false)


## What dress() depends on, as text: two requests with the same key dress the same figure. Everything but the face's
## own choices (eye set and its colors, lids, mouth, brow color): the body, head and its ears, skin tone and what is worn, with each
## worn item and feature as it is now, so that any change to them is seen however it was made.
## The character's beard that hangs, as the figure names it ("by").
const BEARD := "beard"
## Above every stack order (GarmentItem.stack_order: a layer's rank, 0 to 4, * 1000 + a draw order under 1000): the
## hanging beard's place. Five layers (GarmentItem.LAYERS; a test holds the two together).
const AFTER_ALL := 5 * 1000


static func dress_key(req: CharacterRequest) -> String:
	var parts: Array = [req.body_id, req.head_shape, req.ears, req.skin_tone, req.hair_color, req.solo_item, req.worn, req.features,
		FacialHairSettings.clean(req.facial), req.mustache_shape, req.beard_hang, req.beard_tip, _hair_of(req), req.hair_tie]
	var w := req.game_file
	if w != null:
		parts.append(w.get_instance_id())
		for entry in req.worn + req.features:
			var it := w.item(String((entry as Dictionary).get("item", "")))
			parts.append(it.to_json() if it != null else null)
		parts.append(ClothSymbols.key_of(req))
	return var_to_str(parts)


## The character's hair as it is built: the values that apply, with no bangs or spikes under a mask (every mask the game has
## covers the whole face, the forehead too).
static func _hair_of(req: CharacterRequest) -> Dictionary:
	if not _helmets(req).is_empty():
		return HairSettings.under_helmet(HairSettings.clean(req.hair, not MaskSettings.clean(req.mask).is_empty()))
	return HairSettings.clean(req.hair, not MaskSettings.clean(req.mask).is_empty())


## The helmet worn (LowpolyHelmet), as a list of one or none: hair lies flat under it. Of hats made of parts only the first worn is
## built, so a helmet after another hat is not there.
static func _helmets(req: CharacterRequest) -> Array:
	if req.game_file != null:
		for e: Dictionary in req.worn:
			var it := req.game_file.worn_item(e)
			if it != null and it.is_parts_hat() and (req.solo_item.is_empty() or it.id == req.solo_item):
				return [it] if LowpolyHelmet.is_helmet(it) else []
	return []


## The face drawn on a dressed figure (as dress() makes it), the marks on its bare skin (LowpolySkin), its glasses and
## mask, and what it holds: on a copy of it, unless
## `copy` is false, so that the editor can keep a dressed figure and draw another face, or another held item, on it
## when only those change.
static func face_on(library: LowpolyLibrary, dressed: Array, req: CharacterRequest, copy: bool = true) -> LowpolyFigure:
	var f: LowpolyFigure = dressed[0]
	if copy:
		f = f.copy()
	f.scale = scale_of(req.scale)
	var faced := f.polygons.size()
	var head := library.head(req.head_shape, req.ears)
	var skin: Color = GameColors.skin_tones(req.skin_tone)[1]
	var raise := library.body(req.body_id).head_raise
	# a child has no age lines, on its face or its body, whatever is asked for (owner, 2026-12: "no age lines on a
	# child"; dress.py)
	var age := LowpolyAge.NONE if library.body(req.body_id).child else req.age_lines
	_draw_face(f, head, raise, req, skin, dressed[1], age)
	# the marks on the body's bare skin, as dressed (here, with the face: a change of them dresses nothing again).
	# Where they lie hangs on the dressing alone, so it is worked out once a dressing and kept in it (dressed[2]):
	# a blink or another face only colors and adds them again
	var body := library.body(req.body_id)
	var kept: Dictionary = dressed[2] if dressed.size() > 2 else {}
	var key := "%s %s %s %s %d" % [req.body_id, req.muscle, LowpolyAge.clean(age), req.genitals, faced]
	if not kept.has(key):
		kept[key] = LowpolySkin.placed(f, faced, body, library.region_map(), req.muscle, age, req.genitals)
	LowpolySkin.put(f, kept[key], skin, CharacterRequest.hair_tones(req)[1], age)
	if MaskSettings.clean(req.mask).is_empty():
		LowpolyGlasses.add(f, head, raise, req.glasses)              # a full-face mask is worn over them: not drawn
	LowpolyMask.add(f, head, raise, req.mask)
	MirrorCuts.figure(f, faced)                  # the face's cuts mirror too (glasses and masks are made so)
	_hold(f, req)
	return f


## The face alone, as face_on draws it (the eyes, lids, brows and mouth; no age lines, which no expression changes): a
## figure with nothing else in it. What the game changes in play is this much of a figure (GameCharacter.set_expression).
static func face_alone(library: LowpolyLibrary, dressed: Array, req: CharacterRequest) -> LowpolyFigure:
	var f := LowpolyFigure.new()
	_draw_face(f, library.head(req.head_shape, req.ears), library.body(req.body_id).head_raise, req,
		GameColors.skin_tones(req.skin_tone)[1], dressed[1], LowpolyAge.NONE)
	MirrorCuts.figure(f)
	return f


## What is held and carried alone, on a figure as dressed: its hands, closed where they hold something, where each item
## hangs (LowpolyFigure.hung) and the arms' held pose. No face, and the items' polygons are not in it. What the game
## changes when somebody takes something is this much of a figure (GameCharacter.hold).
static func held_alone(dressed: Array, req: CharacterRequest) -> LowpolyFigure:
	var f: LowpolyFigure = (dressed[0] as LowpolyFigure).copy()
	f.scale = scale_of(req.scale)
	f.hung_only = true
	_hold(f, req)
	return f


## What a face hangs on beside its expression (the lids, the mouth, the look) and the dressing.
static func face_key(req: CharacterRequest) -> Array:
	return [req.eye_set_id, req.eye_palette, req.eye_color, req.skin_tone, CharacterRequest.brow_color_of(req),
		req.eye_size, req.long_lashes]


static func _warn_short(f: LowpolyFigure, it: GarmentItem, how: String, left: bool, miss: float) -> void:
	if miss > HeldItemShape.SHORT_OF_GRIP:
		f.warnings.append("%s: %sthe %s hand falls %.1f units short of its grip" % [it.name, how, "left" if left else "right", miss])


## Held items, each at the palm of its hand and riding that hand (HeldItemShape), the hand closed round it into a
## fist (HeldItemShape.close_hand); then carried items, each hanging at its spot on the body (HeldItemShape.add_carried).
## How each is held is HeldItemShape.ways_of: an item with a second grip in both hands (both_hands), both closed, or, with
## CharacterRequest.aiming, aimed (aimed); any item over its shoulder (over_shoulder) if its entry says "over", in the one
## hand, the other arm free; and seated or sneaking (CharacterRequest.stance), otherwise again. But for an item simply held in one hand, the arms take a held pose (LowpolyFigure.held_pose),
## and the figure's warnings say if a hand falls short of the item.
## One item per hand and per spot: a second for the same one is left out, and the figure's warnings say so.
static func _hold(f: LowpolyFigure, req: CharacterRequest) -> void:
	if req.game_file == null:
		return
	var sides := {}
	var taken_up: Array = []                         # [item, over its shoulder, side, palette], one for each hand
	if req.gripping:
		HeldItemShape.close_hand(f, RegionMap.SIDE_RIGHT)
		HeldItemShape.close_hand(f, RegionMap.SIDE_LEFT)
	for entry in (req.held if not req.gripping else []):
		var e: Dictionary = entry
		var it := req.game_file.item(String(e.get("item", "")))
		var side := String(e.get("side", RegionMap.SIDE_RIGHT))
		if it == null or not it.is_held() or not (side in [RegionMap.SIDE_LEFT, RegionMap.SIDE_RIGHT]):
			continue
		var both := HeldItemShape.two_handed(it)
		var other := HeldItemShape.other_side(side)
		var taken := side if sides.has(side) else (other if both and sides.has(other) else "")
		if not taken.is_empty():
			f.warnings.append("%s: the %s hand already holds %s" % [it.name,
				"left" if taken == RegionMap.SIDE_LEFT else "right", sides[taken]])
			continue
		sides[side] = it.name
		if both:
			sides[other] = it.name                   # over a shoulder too: it comes back into both hands
		taken_up.append([it, bool(e.get("over", false)), side, String(e.get("palette", ""))])
	var ways := HeldItemShape.ways_of(taken_up, req.aiming, req.stance, req.seated_hold)
	for i in taken_up.size():
		var it: GarmentItem = taken_up[i][0]
		var side: String = taken_up[i][2]
		var other := HeldItemShape.other_side(side)
		var colors := _item_colors(req, it, taken_up[i][3])
		var way := ways[i]
		var hold := HeldItemShape.held_in(f, it, side, way)      # worked out before a hand is closed
		HeldItemShape.close_hand(f, side)
		if way in HeldItemShape.IN_BOTH:
			HeldItemShape.close_hand(f, other)
		HeldItemShape.add_to_figure(f, it, colors, side, hold.get("place", []))
		f.held_pose.merge(hold.get("pose", {}))
		var left := side == RegionMap.SIDE_LEFT
		match way:
			HeldItemShape.AIMED, HeldItemShape.AIMED_SEATED:
				_warn_short(f, it, "aimed, ", left, float(hold["miss"][0]))
				_warn_short(f, it, "aimed, ", not left, float(hold["miss"][1]))
			HeldItemShape.POINTED, HeldItemShape.POINTED_SEATED:
				if float(hold["miss"]) > 0.5 or float(hold["off"]) > 1.0:
					f.warnings.append("%s: aimed, it points %.1f degrees off the target: a pistol's grip aims well, a sword's does not" % [
						it.name, float(hold["off"])])
			HeldItemShape.OVER_SHOULDER:
				_warn_short(f, it, "over the shoulder, ", left, float(hold["miss"]))
				if float(hold["past"]) < 0.0:
					f.warnings.append("%s: too short to rest on the shoulder, by %.1f units" % [it.name, -float(hold["past"])])
			HeldItemShape.RAISED, HeldItemShape.RAISED_AIMING, HeldItemShape.RAISED_AIMING_SEATED:
				_warn_short(f, it, "held up, ", left, float(hold["miss"]))
			HeldItemShape.UPRIGHT:
				_warn_short(f, it, "upright, ", left, float(hold["miss"]))
			HeldItemShape.LAP, HeldItemShape.CHEST:
				_warn_short(f, it, "seated, ", not left, float(hold["miss"]))
			HeldItemShape.BOTH_HANDS, HeldItemShape.SNEAKING:
				_warn_short(f, it, "", not left, float(hold["miss"]))
	var spots := {}
	for entry in req.carried:
		var e: Dictionary = entry
		var it := req.game_file.item(String(e.get("item", "")))
		var spot := String(e.get("spot", ""))
		if it == null or not it.is_held() or not (spot in HeldItemShape.SPOTS):
			continue
		if spots.has(spot):
			f.warnings.append("%s: the %s already carries %s" % [it.name, HeldItemShape.spot_label(spot).to_lower(),
				spots[spot]])
			continue
		spots[spot] = it.name
		HeldItemShape.add_carried(f, it, _item_colors(req, it, String(e.get("palette", ""))), spot)


## An item's colors by role, in a palette ("" or one it lacks: its first).
static func _item_colors(req: CharacterRequest, it: GarmentItem, palette: String) -> Dictionary:
	if not it.has_palette(palette):
		palette = it.first_palette()
	var colors := {}
	for role in it.roles:
		colors[role] = CharacterRequest.role_tones(req, it.id, palette, role)[1]
	return colors


## Everything but the face: [the dressed figure, its facial hair (what the face needs to know of it), what face_on
## keeps of it (where the skin marks lie)], or [] if the library has no such body or head.
static func dress(library: LowpolyLibrary, req: CharacterRequest) -> Array:
	var skin: Color = GameColors.skin_tones(req.skin_tone)[1]
	var base := LowpolyFigure.make(library, req.body_id, req.head_shape, skin, req.ears)
	if base == null:
		return []
	var body := library.body(req.body_id)
	var head := library.head(req.head_shape, req.ears)
	var raise := body.head_raise
	var f := base
	# the character's own: no item is behind it. A child has none, whatever is asked for (owner, 2026-12, of a child
	# with a full beard: "This combination should never work"): here, so that no way of making a request gets round it
	var whiskers: Array = [] if body.child else LowpolyFacialHair.whiskers(req)
	var hair := _hair_of(req)                             # its own too: the values as built
	var grown := LowpolyHair.claims_head(hair)
	if not whiskers.is_empty() or grown:
		_grow_hair(base, head, raise, whiskers, hair, req)
	var shapes: Array = []
	var hats: Array = []                                  # hats made of parts: [item, colors], as worn
	var cuts: Array = []                                  # what is cut into the front of the torso (LowpolyFront)
	var layers: Array = _layers(req, base.warnings, shapes, hats, cuts, LowpolyFront.width(body)) if req.game_file != null else []
	if req.beard_hang > 0 and not body.child:             # the character's own too: a beard that hangs, built after every
		# other shape that lies on the figure (all stack below AFTER_ALL), so that it lies over what is at the neck, a
		# lowered hood's collar too; a raised hood still comes after it and stands clear of it
		shapes.append([false, AFTER_ALL, shapes.size(), BEARD, "beard",
			LowpolyDrawn.beard_params(req.beard_hang, req.beard_tip, req.facial),
			{"hair": CharacterRequest.hair_tones(req)[1]}])
	var surface := {}
	var bare_count := base.points.size()                 # the body's corners, then the head's (after hair and facial hair)
	var uncut := base.polygons
	var mixes := {}                                       # a new corner: a mix of the body's own corners
	if not cuts.is_empty():                               # an open front, a collar, a tie: cut into the torso (its new
		LowpolyFront.cut(base, body, library.region_map(), cuts, mixes)   # corners come after the head's)
	if not layers.is_empty() or not whiskers.is_empty() or grown:  # hair on a bare figure is dressed all the same
		var dressed := _dress(base, layers, uncut, mixes)
		f = dressed[0]
		surface = dressed[1]
		# each piece on the right cut into triangles as its mirror twin on the left is (MirrorCuts), before anything is
		# laid on it, so that what is laid on it mirrors too; then again for the shapes, and for the face
		MirrorCuts.figure(f)
	if _helmets(req).any(LowpolyHelmet.covers_ears):      # ears a helmet covers are left out
		f.polygons = f.polygons.filter(func(p: Dictionary) -> bool: return String(p["at"]) != "ear")
	if req.game_file != null:
		ClothSymbols.put(f, body, req)
		ClothDetails.put(f, body, req)
	var back := String(hair["hair_back"])
	var own_hair := back != HairSettings.NONE or String(hair["hair_on_top"]) != HairSettings.NONE \
		or String(hair["hair_locks"]) != HairSettings.NONE
	if not shapes.is_empty() or own_hair or not hats.is_empty():
		var shaped := f.polygons.size()
		_add_shapes(f, body, head, surface, shapes, bare_count, hair if own_hair else {}, req, layers, hats)
		MirrorCuts.figure(f, shaped)
		LowpolyShapes.follow_clavicles(f, shaped, body)   # the shapes follow the shoulder shrug
		ClothSymbols.below_hoods(f, shaped)
	_mark_hard(f, req)
	return [f, whiskers, {}]            # {}: what face_on works out once a dressing


## A hard item (armor, a boot: GarmentItem.EdgeStyle.HARD) is drawn flat, every polygon one shade with crisp edges,
## on the smoothly shaded figure (owner, 2026-12; lowpoly/dress.py, rule 7). Each of its polygons gets hard: true and
## its hanging cloth `hard`; LowpolyRig gives them their own normals. They bend at the joints as anything else does.
static func _mark_hard(f: LowpolyFigure, req: CharacterRequest) -> void:
	var hard := {}
	if req.game_file != null:
		for entry in req.worn:
			var id := String((entry as Dictionary).get("item", ""))
			var it := req.game_file.item(id)
			if it != null and it.edge_style == GarmentItem.EdgeStyle.HARD:
				hard[id] = true
	for p in f.polygons:
		p["hard"] = hard.has(String(p["by"]))
	for c in f.cloths:
		(c as LowpolyCloth).hard = hard.has((c as LowpolyCloth).by)


## Every worn item and feature, in the order worn: {cov: region -> {role, bulk}, order, rank (its layer's number, -1
## for a feature), colors: role -> Color, id}.
## Straps,
## skirts and capes to `shapes`: [hangs, draw order, number, item, kind, settings, colors]. Hats made of parts to
## `hats`: [item, colors], in the order worn. An open front, a shirt's collar and a tie to `cuts`: [kind, settings, item,
## its layer's number, its draw order, its colors, its regions] (LowpolyFront.cut); a skirt on an item with an open
## front parts as far as the front's cutaway, drawn `wide` times as wide (LowpolyFront.width of the body).
static func _layers(req: CharacterRequest, warnings: Array[String], shapes: Array, hats: Array = [],
		cuts: Array = [], wide: float = 1.0) -> Array:
	var out: Array = []
	var features_from := req.worn.size()
	var all: Array = req.worn + req.features
	for index in all.size():
		var e: Dictionary = all[index]
		var id := String(e.get("item", ""))
		var it := req.game_file.worn_item(e)
		if it == null:
			warnings.append("%s: not in the game file" % id)
			continue
		# soloing an item hides the other clothes; hair and facial hair stay
		if index < features_from and not req.solo_item.is_empty() and it.id != req.solo_item:
			continue
		var palette := String(e.get("palette", ""))
		if not it.has_palette(palette):
			palette = it.first_palette()
		var colors := {}
		for role in it.roles:
			colors[role] = CharacterRequest.role_tones(req, it.id, palette, role)[1]
			var key := it.color_name_for(palette, role)
			if not GameColors.is_reference(key) and not GameColors.has(key):
				warnings.append("%s: its %s color %s is not one of the game's colors, so it shows magenta" % [
					it.id, role, "is not set" if key.is_empty() else "'%s'" % key])
		var cov := it.effective_coverage()
		if it.is_parts_hat():
			hats.append([it, colors])
		var specials := ClothWear.specials_of(it, e.get("open"))
		colors = ClothWear.colors_of(it, colors)
		var fronts: Array = []
		var gap := 0.0                                    # an open front's cutaway: a skirt worn with it parts as far,
		for s: Dictionary in specials:                    # as wide as the front is drawn on this body
			if String(s.get("type", "")) == "front":
				gap = LowpolyFront.cutaway_of(s["params"]) * wide
		for s: Dictionary in specials:
			var type := String(s.get("type", ""))
			var params: Dictionary = s["params"]
			for role in _roles_read(type, params):
				if not colors.has(role):
					warnings.append("%s: its %s colors with a role named '%s', which the item does not have" % [
						it.id, type.replace("_", " "), role])
			if LowpolyFront.KINDS.has(type):              # cut into the torso's front: see dress()
				var mine := cov
				cov = LowpolyFront.coverage(type, params)
				for key in mine.keys():
					cov[key] = mine[key]
				fronts.append([type, params])
				continue
			if not LowpolyShapes.BUILT.has(type):
				if type == "shape":
					warnings.append("%s: its old drawn shape is not on the low-poly figure (the shapes of their own replace it)" % it.id)
				else:
					warnings.append("%s: its %s is not on the low-poly figure yet" % [it.id, type.replace("_", " ")])
				continue
			var own := cov
			cov = LowpolyShapes.coverage(type, params)      # the shape's regions, then the item's own over them
			for key in own.keys():
				cov[key] = own[key]
			if type == "skirt" and gap > 0.0:
				params = params.duplicate()
				params[LowpolyShapes.FRONT_GAP] = gap
			# laid in the order of the layers, then the kind's own order: a cloak (outerwear) hangs over a skirt
			shapes.append([LowpolyShapes.HANGS.has(type), it.stack_order(), shapes.size(), it.id, type, params, colors])
		if it.layer_rank() == GarmentItem.LAYERS.find(GarmentItem.LAYER_UNDER):
			var tight := {}                               # underclothes are skin-tight, whatever bulk they were given
			for key in cov.keys():
				tight[key] = {"role": (cov[key] as Dictionary)["role"], "bulk": 0}
			cov = tight
		out.append({"cov": cov, "order": it.draw_order, "rank": it.layer_rank(), "colors": colors, "id": it.id})
		for fr in fronts:
			cuts.append([fr[0], fr[1], it.id, it.layer_rank(), it.draw_order, colors, cov])
	return out


## The roles a special shape reads with these settings (SpecialItem.roles_of, less any the settings leave unused).
static func _roles_read(type: String, params: Dictionary) -> Array:
	if LowpolyFront.KINDS.has(type):
		return LowpolyFront.roles_read(type, params)
	var out: Array = SpecialItem.roles_of(type).keys()
	if type == "hood" and not LowpolyShapes._flag(params.get("lined", false)):
		out.erase("lining")
	if (type == "skirt" or type == "cape") and not LowpolyShapes._flag(params.get("hem_trim", true)):
		out.erase("hem")
	return out


## Hair and facial hair: the head's polygons cut along each one's areas, in full precision, and the pieces it covers
## given its claim: facial hair first, each length in turn, then the hair (LowpolyHair). The head's corners are then
## made again from the pieces, welded where they meet (to a ten-thousandth, as the garment rules weld corners).
## hair: the character's hair as built (HairSettings.clean); with hair on the sides of the head the sideburns run up
## into it.
static func _grow_hair(f: LowpolyFigure, head: LowpolyLibrary.Head, raise: float, whiskers: Array, hair: Dictionary,
		req: CharacterRequest) -> void:
	var first_poly := f.polygons.size() - head.polygons.size()
	var first_point := f.points.size() - head.points.size()
	var recs: Array = []
	for i in head.polygons.size():
		var hp: Dictionary = head.polygons[i]
		var pts := PackedFloat64Array()
		for k in hp["corners"]:
			pts.append_array(f.point64(first_point + int(k)))
		recs.append({"pts": pts, "at_key": hp["at_key"], "poly": f.polygons[first_poly + i], "claims": []})
	var on_sides := String(hair["cut_sides"]) != HairSettings.NONE
	for w in whiskers:
		recs = LowpolyFacialHair.on_head(recs, head, w["parts"], w["claim"], on_sides, raise, String(w["shape"]))
	var tones := CharacterRequest.hair_tones(req)
	recs = LowpolyHair.on_head(recs, head, hair, tones[1],
		GameColors.skin_like_tones(GameColors.stubble_color(req.skin_tone, tones[1]))[1], raise)
	f.points.resize(first_point)
	f.points64.resize(3 * first_point)
	f.weights.resize(first_point)
	f.polygons.resize(first_poly)
	var index := {}
	for r in recs:
		var pts: PackedFloat64Array = r["pts"]
		var corners := PackedInt32Array()
		for i in pts.size() / 3:
			var key := Vector3i(roundi(pts[3 * i] * 1e4), roundi(pts[3 * i + 1] * 1e4), roundi(pts[3 * i + 2] * 1e4))
			if not index.has(key):
				index[key] = f.add_point(Vec64.at(pts, i), {"head": 1.0})
			corners.push_back(index[key])
		var poly: Dictionary = (r["poly"] as Dictionary).duplicate()
		poly["corners"] = corners
		if not (r["claims"] as Array).is_empty():
			poly["claims"] = r["claims"]
		f.polygons.append(poly)


## The garment rules. Returns [the dressed figure, the dressed surface: {corner: where it went}, for every corner
## that moved, as the polygon with the most bulk on it carries it (what the special shapes measure)].
static func _dress(base: LowpolyFigure, layers: Array, uncut: Array = [], mixes: Dictionary = {}) -> Array:
	var polys := base.polygons
	if uncut.is_empty():
		uncut = polys

	# rule 6: which worn item shows on each polygon (the highest layer; within a layer the larger bulk, then the
	# higher draw order), counting what claims the polygon (facial hair and hair on the head: under every layer; a
	# lapel, a collar's points and a tie on the torso: in their items' layers, LowpolyFront), and how far out the
	# surface stands there: the largest bulk of anything worn on it. Where an open front is cut, its item does not
	# cover. Ears stay skin.
	var win: Array = []                 ## per polygon: [] or [the surface's bulk, draw order, color, item], and for a
	                                    ## lapel that shows [how it rolls, the most bulk of all else there]
	var claimed := {}                   ## the polygons a lapel, a collar's points or a tie shows on (hair on the head too), by number
	for p in polys:
		var best: Array = []            ## [layer rank, its own bulk, draw order, color, item, how it rolls, its number]
		var most := 0.0
		var seen := PackedFloat64Array()
		if not bool(p["hidden"]) and String(p["at"]) != "ear":
			var opened: Array = p.get("open", [])
			for layer in layers:
				var cov: Dictionary = layer["cov"]
				if not cov.has(p["region"]) or opened.has(layer["id"]):
					continue
				var e: Dictionary = cov[p["region"]]
				var mine := [int(layer["rank"]), float(int(e["bulk"])), int(layer["order"]),
					(layer["colors"] as Dictionary).get(String(e["role"]), Color.MAGENTA), layer["id"], null, seen.size()]
				most = maxf(most, float(mine[1]))
				seen.append(float(mine[1]))
				if best.is_empty() or _over(mine, best):
					best = mine
			for c in p.get("claims", []):
				var claim: Array = c
				var mine2 := [int(claim[4]) if claim.size() > 4 else GarmentItem.FEATURE_RANK, float(claim[0]), int(claim[1]),
					claim[2], claim[3], claim[5] if claim.size() > 5 else null, seen.size(), true]
				most = maxf(most, float(mine2[1]))
				seen.append(float(mine2[1]))
				if best.is_empty() or _over(mine2, best):
					best = mine2
		if best.size() > 7:
			claimed[win.size()] = true
		if best.is_empty():
			win.append([])
		elif best[5] == null:
			win.append([most, best[2], best[3], best[4]])
		else:
			var others := 0.0
			for k in seen.size():
				if k != int(best[6]):
					others = maxf(others, seen[k])
			win.append([most, best[2], best[3], best[4], [best[5], others]])

	# Each corner's normal (the sum of its visible polygons' area-weighted normals, as they were before the front was
	# cut: a cut changes who shows, not how the cloth stands out), which way it stands out (_way; a corner the cut made,
	# the mix of the ways of the corners it was cut between, as long as one), the most bulk worn on it, and who is
	# across each edge.
	var normals := PackedFloat64Array()
	normals.resize(base.points64.size())
	normals.fill(0.0)
	for p in uncut:
		var corners: PackedInt32Array = p["corners"]
		if not bool(p["hidden"]):
			var n := PackedFloat64Array([0.0, 0.0, 0.0])
			for a in corners.size():
				n = Vec64.add(n, Vec64.cross(base.point64(corners[a]), base.point64(corners[(a + 1) % corners.size()])))
			for k in corners:
				for c in 3:
					normals[3 * k + c] += n[c]
	var ways := PackedFloat64Array()
	ways.resize(normals.size())
	for k in base.points64.size() / 3:
		var u := _way(Vec64.at(normals, k))
		for c in 3:
			ways[3 * k + c] = u[c]
	for k in mixes.keys():
		var u := PackedFloat64Array([0.0, 0.0, 0.0])
		for c in (mixes[k] as Dictionary).keys():
			u = Vec64.add(u, Vec64.mul(_way(Vec64.at(normals, int(c))), float(mixes[k][c])))
		var ln := Vec64.norm(u)
		u = Vec64.div(u, ln) if ln > 1e-12 else PackedFloat64Array([0.0, 0.0, 0.0])
		for c in 3:
			ways[3 * int(k) + c] = u[c]
	var most := {}                      ## corner -> [bulk, polygon]: the first polygon with the most bulk on it
	var across := {}
	for i in polys.size():
		var corners: PackedInt32Array = polys[i]["corners"]
		if not bool(polys[i]["hidden"]):
			var b := 0.0 if (win[i] as Array).is_empty() else float(win[i][0])
			for k in corners:
				if not most.has(k) or b > float(most[k][0]):
					most[k] = [b, i]
		for a in corners.size():
			var edge := _edge(corners[a], corners[(a + 1) % corners.size()])
			if not across.has(edge):
				across[edge] = []
			(across[edge] as Array).append(i)

	var f := LowpolyFigure.new()
	f.body_id = base.body_id
	f.head_shape = base.head_shape
	f.head_scale = base.head_scale
	f.parts = base.parts
	f.torso = base.torso
	f.pockets = base.pockets
	f.warnings = base.warnings
	f.points = base.points.duplicate()
	f.points64 = base.points64.duplicate()
	f.weights = base.weights.duplicate()
	var welded := {}                    ## a lifted corner, by its source corner and where it went -> its number

	var lifted_at := func(i: int, k: int) -> PackedFloat64Array:
		var w: Array = win[i]
		if w.is_empty():
			return base.point64(k)
		if w.size() > 4:                # a lapel: its own roll, or more if anything else there is
			var v := base.point64(k)
			return _moved(polys[i], v, Vec64.at(ways, k), maxf(LowpolyFront.roll_bulk(w[4][0], v), float(w[4][1])))
		return _moved(polys[i], base.point64(k), Vec64.at(ways, k), float(w[0]))
	var corner_of := func(i: int, k: int) -> int:
		var w: Array = win[i]
		if w.is_empty() or float(w[0]) == 0.0:
			return k
		var at: PackedFloat64Array = lifted_at.call(i, k)
		var key := Vector4i(k, roundi(at[0] * 1e4), roundi(at[1] * 1e4), roundi(at[2] * 1e4))
		if not welded.has(key):
			welded[key] = f.add_point(at, base.weights[k])
		return welded[key]

	for i in polys.size():
		var p: Dictionary = polys[i]
		var w: Array = win[i]
		var corners: PackedInt32Array = p["corners"]
		if w.is_empty():
			f.polygons.append(_poly(p, corners, p["color"], ""))
			continue
		var bulk := float(w[0])
		var lifted := PackedInt32Array()
		for k in corners:
			lifted.push_back(corner_of.call(i, k))
		f.polygons.append(_poly(p, lifted, w[2], w[3]))
		if claimed.has(i):
			f.polygons[-1]["claimed"] = true
		if bulk == 0.0:
			continue
		# rule 2: a hem steps down to each neighbor that has less bulk
		for a in corners.size():
			var ka := corners[a]
			var kb := corners[(a + 1) % corners.size()]
			var o := -1
			for j in across[_edge(ka, kb)]:
				if int(j) != i:
					o = int(j)
					break
			if o < 0 or bool(polys[o]["hidden"]):
				continue
			var m := 0.0 if (win[o] as Array).is_empty() else float(win[o][0])
			if m >= bulk:
				continue
			# wound to face out over the step, toward the neighbor: this polygon runs ka to kb, so the hem runs the
			# other way round (the same way round, it faced back into the garment and was never drawn)
			var hem := PackedInt32Array([corner_of.call(o, ka), corner_of.call(o, kb), corner_of.call(i, kb), corner_of.call(i, ka)])
			var gap := maxf(Vec64.norm(Vec64.sub(f.point64(hem[0]), f.point64(hem[3]))),
				Vec64.norm(Vec64.sub(f.point64(hem[1]), f.point64(hem[2]))))
			if gap > 1e-6:
				var h := _poly(p, hem, w[2], w[3])
				h["hem"] = true
				if claimed.has(i):
					h["claimed"] = true
				f.polygons.append(h)

	var surface := {}
	for k in most.keys():
		if float(most[k][0]) > 0.0:
			surface[k] = lifted_at.call(int(most[k][1]), int(k))
	return [f, surface]


## Whether one claim on a polygon ([layer rank, bulk, draw order, ...]) shows over another: a higher layer, then
## within a layer more bulk, then a higher draw order. Equal in all three, the one worn first stays.
static func _over(a: Array, b: Array) -> bool:
	if int(a[0]) != int(b[0]):
		return int(a[0]) > int(b[0])
	if float(a[1]) != float(b[1]):
		return float(a[1]) > float(b[1])
	return int(a[2]) > int(b[2])


static func _edge(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


static func _poly(like: Dictionary, corners: PackedInt32Array, color: Color, by: String) -> Dictionary:
	var out := like.duplicate()
	out.erase("claims")
	out.erase("open")
	out["corners"] = corners
	out["color"] = color
	out["by"] = by
	return out


## Which way a corner stands out for one step of bulk, from its normal (rule 2: sideways; rule 3: along the normal
## where the body faces up or down); nothing if it has no normal. Full precision.
static func _way(normal: PackedFloat64Array) -> PackedFloat64Array:
	var ln := Vec64.norm(normal)
	if ln < 1e-9:
		return PackedFloat64Array([0.0, 0.0, 0.0])
	var n := Vec64.div(normal, ln)
	var flat := Vec64.v(n[0], n[1], 0.0)
	var fl := Vec64.norm(flat)
	return Vec64.div(flat, fl) if (absf(n[2]) < 0.7 and fl > 1e-9) else n


## Where a corner goes when its polygon is lifted by that much bulk, the way it stands out (_way; rules 3 and 8 here).
## Full precision.
static func _moved(p: Dictionary, v: PackedFloat64Array, way: PackedFloat64Array, bulk: float) -> PackedFloat64Array:
	if bulk == 0.0 or Vec64.norm(way) < 1e-12:
		return v
	var step := bulk * BULK_UNIT
	var flat := Vec64.v(way[0], way[1], 0.0)
	var fl := Vec64.norm(flat)
	var d := Vec64.mul(way, step)
	if v[2] + d[2] < 0.0 and fl > 1e-9:                                                # rule 3: not below the floor
		d = Vec64.mul(Vec64.div(flat, fl), step)
		d[2] = -v[2]
	var part := String(p["part"])
	if part.begins_with("thigh") or part.begins_with("shin") or part.begins_with("foot"):   # rule 8: the gap between the legs
		var left := RegionMap.key_side(String(p["region"])) == RegionMap.SIDE_LEFT
		d[0] = maxf(d[0], 0.0) if left else minf(d[0], 0.0)
	return Vec64.add(v, d)


# ------------------------------------------------------------------------------------------- the shapes ---

## Special shapes, measured from the dressed figure: those that lie on it first (a raised hood last of them, so that
## it stands clear of a ponytail or a bun; a lowered one lies on the back under them), then hanging cloth by layer
## and then draw order (GarmentItem.stack_order), each hanging over everything before it (laid standing, so the
## next one hangs over it).
## hair: the character's hair as built, if it has shapes of its own ({} if not): a bob's drop, a ponytail or a bun, and
## what stands on top are built before any other shape (spikes and a crest not under a hat that covers the crown, nor
## under a raised hood); hair that hangs down the back last of all, clear of everything worn, a cape too (a raised
## hood has it inside). A hat made of parts last of all (LowpolyHat), fitted over the head and everything on it; one is
## worn at a time (hats: [item, colors], from _layers); spikes and a crest are left off under it.
static func _add_shapes(f: LowpolyFigure, body: LowpolyLibrary.Body, head: LowpolyLibrary.Head, surface: Dictionary,
		shapes: Array, bare_count: int, hair: Dictionary = {}, req: CharacterRequest = null, layers: Array = [],
		hats: Array = []) -> void:
	var fit := LowpolyShapes.Fit.new()
	fit.body = body
	fit.figure = f
	fit.surface = surface
	fit.cx = 12.0
	if head != null:
		var first := body.points.size()
		fit.use_head(head, body.head_raise, first, bare_count - first)
	if shapes.any(func(s: Array) -> bool: return String(s[4]) == "armor"):
		LowpolyArmor.press(fit)                           # armor presses the chest under it
	var raised_hood := func(s: Array) -> bool:
		return String(s[4]) == "hood" and LowpolyShapes._flag(LowpolyShapes.settings("hood", s[5])["raised"])
	var order := shapes.duplicate()
	order.sort_custom(func(a: Array, b: Array) -> bool:
		if bool(a[0]) != bool(b[0]):
			return not bool(a[0])
		var ha: bool = raised_hood.call(a)
		var hb: bool = raised_hood.call(b)
		if ha != hb:
			return not ha
		if int(a[1]) != int(b[1]):
			return int(a[1]) < int(b[1])
		return int(a[2]) < int(b[2]))
	var rest := LowpolyPose.rest()
	var hood_up := false
	for s in shapes:
		hood_up = hood_up or raised_hood.call(s)
	var put := func(made: Array, kind: String, item_id: String) -> void:
		for q in made:
			var pts: PackedFloat64Array = q["pts"]
			var shares: Array = q["shares"]
			var corners := PackedInt32Array()
			for i in pts.size() / 3:
				corners.push_back(f.add_point(Vec64.at(pts, i), (shares[i] as Dictionary).duplicate()))
			f.polygons.append({"corners": corners, "color": q["color"], "region": "", "part": String(q.get("part", "chest")),
				"piece": "shape:" + kind, "hidden": false, "by": item_id, "at": ""})
			if q.has("see_through"):
				f.polygons[-1]["see_through"] = q["see_through"]
			if q.has("stiff"):
				f.polygons[-1]["stiff"] = true
	var hangs_long := false
	var locks := HairSettings.NONE                        # the locks beside the face: none under a raised hood
	var hair_color := Color.MAGENTA
	if not hair.is_empty() and head != null and req != null:
		hair_color = CharacterRequest.hair_tones(req)[1]
		var back := String(hair["hair_back"])
		var on_top := String(hair["hair_on_top"])
		var hatted := hood_up or not hats.is_empty()
		for layer in layers:
			if int(layer["rank"]) > GarmentItem.FEATURE_RANK:
				for key in (layer["cov"] as Dictionary).keys():
					hatted = hatted or String(key).begins_with("crown.")
		if back == "bob":
			put.call(LowpolyHair.hanging(fit, back, hair_color), "hair", HairSettings.OWNER)
		if HairSettings.OWN_SHAPES.has(back):
			var tie := GameColors.garment_tones(GameColors.color(req.hair_tie))[1]
			var own := LowpolyDrawn.build(fit, back, HairSettings.OWN_SHAPES[back], {"hair": hair_color, "tie": tie},
				HairSettings.OWNER)
			put.call(own[0], back, HairSettings.OWNER)
			if own.size() > 2:
				f.tail = own[2]
			for note in own[1]:
				f.warnings.append(String(note))
		if on_top == "spikes" and not hatted:
			put.call(LowpolyHair.spikes(head, hair, hair_color, body.head_raise), "hair", HairSettings.OWNER)
		if on_top == "crest" and not hatted:
			put.call(LowpolyHair.crest(head, hair_color, body.head_raise), "hair", HairSettings.OWNER)
		hangs_long = (back == "shoulder" or back == "long") and not hood_up
		locks = HairSettings.NONE if hood_up else String(hair["hair_locks"])
	for at in order.size():
		var shape: Array = order[at]
		var item_id := String(shape[3])
		var kind := String(shape[4])
		var params: Dictionary = shape[5]
		var colors: Dictionary = shape[6]
		var made: Array = []
		match kind:
			"straps": made = LowpolyShapes.straps(fit, params, colors, item_id)
			"armor": made = LowpolyArmor.armor(fit, params, colors, item_id)
			"skirt": made = LowpolyShapes.skirt(fit, params, colors, item_id)
			"cape": made = LowpolyShapes.cape(fit, params, colors, item_id)
			"hood": made = LowpolyHood.hood(fit, params, colors, item_id)
			"beard": made = LowpolyDrawn.build(fit, kind, params, colors, item_id)
			_:
				if SpecialItem.OWN_SHAPES.has(kind):
					made = LowpolyDrawn.build(fit, kind, params, colors, item_id)
		if made.size() < 2:
			f.warnings.append("%s: its %s could not be built" % [item_id, kind])
			continue
		for note in made[1]:
			f.warnings.append(String(note))
		if made.size() > 2:
			f.tail = made[2]
		if not bool(shape[0]):
			put.call(made[0], kind, item_id)
		elif made[0] != null:
			var cloth: LowpolyCloth = made[0]
			cloth.by = item_id
			f.cloths.append(cloth)
			# laid standing only for what hangs over it: a cloth after it (they come last), or hair
			if at < order.size() - 1 or hangs_long or locks != HairSettings.NONE:
				var got := fit.points(cloth.over)
				fit.laid.append_array(cloth.lay(rest, got[0], got[1]))
	if hangs_long:
		var bones: Array = []
		put.call(LowpolyHair.hanging(fit, String(hair["hair_back"]), hair_color, bones), "hair", HairSettings.OWNER)
		if not bones.is_empty():
			f.hang = bones[0]
	if locks != HairSettings.NONE:
		put.call(LowpolyHair.locks(fit, locks, hair_color), "hair", HairSettings.OWNER)
	for k in hats.size():
		var it: GarmentItem = hats[k][0]
		if k > 0:
			f.warnings.append("%s: a second hat made of parts is left out (one is worn at a time)" % it.id)
			continue
		if head == null:
			f.warnings.append("%s: no head to wear it on" % it.id)
			continue
		var on: Array = LowpolyHelmet.on_head(f, it, hats[k][1], head, body.head_raise) if LowpolyHelmet.is_helmet(it) \
			else LowpolyHat.on_head(f, it, hats[k][1], body.head_raise)
		put.call(on[0], LowpolyHat.KIND, it.id)
		for note in on[1]:
			f.warnings.append("%s: %s" % [it.id, note])


# ---------------------------------------------------------------------------------------------- the face ---

## The eyes with their lids and brows (when the game file has an eye set: the one asked for, or its first) and the
## mouth, as their own polygons on the head's flat patches: piece "face", following the head. An eye the eye set has
## not drawn at all is left out.
static func _draw_face(f: LowpolyFigure, head: LowpolyLibrary.Head, raise: float, req: CharacterRequest,
		skin: Color, whiskers: Array, age: String) -> void:
	var count := f.polygons.size()             # the figure as dressed: its head's bare skin takes the age lines
	var face: Array = []
	if req.game_file != null:
		var eyes := req.game_file.eye_set(req.eye_set_id)
		if eyes == null and not req.eye_set_id.is_empty():
			f.warnings.append("eye set '%s': not in the game file; the first one is drawn" % req.eye_set_id)
		if eyes == null and not req.game_file.first_eye_set_id().is_empty():
			eyes = req.game_file.eye_set(req.game_file.first_eye_set_id())
		if eyes == null:
			f.warnings.append("the game file has no eye set: the face has no eyes")
		else:
			var palette := req.eye_palette if eyes.palettes.has(req.eye_palette) else eyes.first_palette()
			var colors := {}
			for role in EyeSet.ROLES:
				colors[role] = req.game_file.eye_role_color(eyes.id, palette, role, req.eye_color)
				var key := eyes.color_name_for(palette, role)
				if key != GameColors.REF_EYE and not GameColors.has(key):
					f.warnings.append("eye set '%s': its %s color %s is not one of the game's colors, so it shows magenta" % [
						eyes.id, role, "is not set" if key.is_empty() else "'%s'" % key])
			colors[LowpolyFace.ROLE_PUPIL] = GameColors.PUPIL
			face = LowpolyFace.eyes(head, eyes, colors, req.lids, GameColors.lid_color(req.skin_tone),
				CharacterRequest.brow_color_of(req), LowpolyFace.size_of(req.eye_size), req.long_lashes, req.look)
	if Mouths.has_state(req.mouth):
		var hides := false
		var shape := FacialHairSettings.DEFAULT_SHAPE
		for w in whiskers:
			if (w["parts"] as Array).has("mustache") and String(w["length"]) != "stubble":
				hides = true
				shape = String(w["shape"])
		face.append_array(LowpolyFace.mouth(head, req.mouth, skin, LowpolyFacialHair.cover(shape) if hides else []))
	for q in face:
		var pts: PackedFloat64Array = q["pts"]
		var corners := PackedInt32Array()
		for i in pts.size() / 3:
			corners.push_back(f.add_point(Vec64.v(pts[3 * i], pts[3 * i + 1], pts[3 * i + 2] + raise), {"head": 1.0}))
		f.polygons.append({"corners": corners, "color": q["color"], "region": "", "part": "head",
			"piece": FACE_PIECE, "hidden": false, "by": "", "at": "", "unlit": q["unlit"], "role": q["role"]})
	LowpolyAge.add(f, count, head, age, LowpolyFace.size_of(req.eye_size), raise, skin)
