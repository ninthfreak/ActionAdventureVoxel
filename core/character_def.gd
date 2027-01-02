@tool
class_name CharacterDef
extends RefCounted

## One saved character: who someone is, as the Preview tab puts a character together and the game builds one. Kept
## in the game file beside the outfits, by id, and refers to the game file's items, eye sets and colors by name.
##
## make_request() turns it into what LowpolyAssembler builds from. The Preview tab makes its request through it too,
## so a saved character is exactly what the Preview showed when it was saved.
##
## What is not here: the pose, the camera and the shading (how it is looked at, not who it is). The eyelids and the
## mouth are the character's resting expression; the game changes them as it goes (GameCharacter.set_expression).

var id: String = ""
var name: String = ""
## Its body: two values and a switch (owner, 2026-12; LowpolyLibrary, "a body is chosen by two values and a switch").
## body_type: 0 (feminine) to 100 (masculine), the androgynous body at 50. body_build: 0 (slim) to 100 (heavy), the
## average at 50. body_short: a short body. A short body has no build: body_build is kept under it, and is the
## character's build again when it is no longer short.
var body_type: int = 100
var body_build: int = 50
var body_short: bool = false
## A child (owner, 2026-12; SPEC.md section 0, "Children"): the one child's body (LowpolyLibrary.CHILD), its head drawn
## at 90%. Body type, build and short are kept under it and not used, and are the character's again when it is no
## longer a child. The scale makes a child a little younger.
var body_child: bool = false
## How big the whole character is (owner, 2026-12): a step from -2 to 2, 0 as the files are, 4% a step
## (LowpolyAssembler.scale_of). Head and all, evenly.
var scale: int = 0
## The name of its body (LowpolyLibrary.body_id_at, or "child"): what the figure is built from. It is not kept in the
## file. Given a body's name, the character takes that body's values (a short body's leaves the build as it was; the
## child's leaves all three as they were); a name that is no body's but begins as one does ("male_giant") is that
## body type's average, and any other changes nothing.
var body_id: String:
	get:
		return LowpolyLibrary.CHILD if body_child else LowpolyLibrary.body_id_at(body_type, body_build, body_short)
	set(value):
		if value == LowpolyLibrary.CHILD:
			body_child = true
			return
		var v := LowpolyLibrary.body_values(value)
		if v.is_empty():
			var at := LowpolyLibrary.SEXES.find(value.get_slice("_", 0))
			if at < 0:
				return
			v = {"type": 50 * at, "build": 50, "short": false}
		body_child = false
		body_type = int(v["type"])
		body_short = bool(v["short"])
		if not body_short:
			body_build = int(v["build"])
var head_shape: String = "round"
## Its ears (owner, 2026-12): a kind of ear on every head (LowpolyLibrary.ear_kinds), "usual", "small", "large" or
## "pointed". An older file's character has the usual ears, as it had.
var ears: String = "usual"
## One of the six skin tones (GameColors.SKIN_TONE_NAMES), or, for a skin that is no natural tone, the name of any of
## the game's colors.
var skin_tone: String = GameColors.DEFAULT_SKIN
## Its hair color: one of the natural hair colors (GameColors.HAIR_COLOR_NAMES), or the name of any of the game's
## colors. It belongs to the character, not to how the hair is worn: the hair, the brows, a beard and stubble all
## take it, and a bald character has one too.
var hair_color: String = GameColors.DEFAULT_HAIR
## Its eye color: one of the natural eye colors (GameColors.EYE_COLOR_NAMES), or the name of any of the game's colors.
var eye_color: String = GameColors.DEFAULT_EYE
## Its eye size (owner, 2026-12): a step from -1 to 1, 0 the usual, 10% a step (LowpolyFace.size_of). The eyes grow
## or shrink about their own middles; glasses and masks stay as they are.
var eye_size: int = 0
## Long lashes (owner, 2026-12): the lash line a little thicker, with three short flicks at its outer end
## (LowpolyFace.LONG_LASH, FLICKS). An older file's character has the usual lashes.
var long_lashes: bool = false
## Age lines (owner, 2026-12; LowpolyAge): "none", "middle_aged", "senior" or "elderly". A few lines on the forehead,
## round the eyes and beside the mouth, more for each age, in the skin's own color made darker. An older file's
## character has none. A child is drawn with none (owner, 2026-12); the value is kept for when it is not one.
var age_lines: String = LowpolyAge.NONE
## Muscle lines (owner, 2026-12; LowpolySkin): "none" or "slight". A few lines on the bare skin of the body: the
## collarbones, the middle of the chest and the back, the same on every body type. Everyone has a belly button
## and nipples without it. An older file's character has none.
var muscle: String = LowpolySkin.NONE
## Genitals (owner, 2026-12; LowpolySkin.GENITALS_CHOICES): "body", "masculine", "feminine" or "none". A simple shape
## at the front of the bare body, there for the game to blur; anything worn over the hips covers it, and a child
## has none. "body", which every character starts with, is the masculine shape on a body type above the middle and
## the feminine one otherwise (genitals_kind), so it follows the body type as that is changed. An older file's
## character has "body".
var genitals: String = LowpolySkin.AS_BODY
var eye_set_id: String = ""
var eye_palette: String = ""
## The hair color whose brow to use instead of the character's own (a natural one, or one of the game's colors);
## "" = the brows follow the hair color.
var brow_hair: String = ""
var lids: String = EyeLids.DEFAULT
var mouth: String = Mouths.DEFAULT
## Hair: the character's own values (HairSettings), in its hair color: there is no hair item. The cut is how long
## the hair is on each of four areas of the scalp; then a front, locks beside the face, what is behind, and what stands on top. hair_tie is
## the color of a ponytail's tie (one of the game's colors, by name).
var cut_top: String = HairSettings.NONE
var cut_sides: String = HairSettings.NONE
var cut_back: String = HairSettings.NONE
var cut_nape: String = HairSettings.NONE
var hair_front: String = HairSettings.NONE
var hair_locks: String = HairSettings.NONE
var hair_back: String = HairSettings.NONE
var hair_on_top: String = HairSettings.NONE
var hair_tie: String = HairSettings.DEFAULT_TIE
## Facial hair: how long the hair is on each of four areas of the face (FacialHairSettings.CHOICES: none, stubble,
## short, medium, long). The character's own values, in its hair color: there is no facial hair item.
var mustache: String = FacialHairSettings.NONE
var sideburns: String = FacialHairSettings.NONE
var goatee: String = FacialHairSettings.NONE
var cheeks: String = FacialHairSettings.NONE
## The mustache's shape (FacialHairSettings.MUSTACHE_SHAPES: full, toothbrush, pencil, walrus); it means nothing
## while the mustache is none.
var mustache_shape: String = FacialHairSettings.DEFAULT_SHAPE
## A beard that hangs below the chin (owner, 2026-12): how far (0 none, 1 to 5: FacialHairSettings.HANG_WORDS) and its
## tip (0 blunt to 3 pointed, or 4 spreading: FacialHairSettings.SPREADING). With hair on the cheeks it grows from the
## whole jaw, otherwise from the chin (where spreading is drawn blunt; the character keeps it). It was a face
## accessory, the long beard, until then.
var beard_hang: int = 0
var beard_tip: int = FacialHairSettings.DEFAULT_TIP
## The face accessory: an item id ("" = none) and its palette ("" = the item's first).
var accessory_id: String = ""
var accessory_palette: String = ""
## Glasses: the character's own values (GlassesSettings): a frame shape ("none" for no glasses), a thickness, lenses,
## and the colors of the frame and of a tinted or solid lens (the game's colors, by name).
var glasses: String = GlassesSettings.NONE
var glasses_thickness: String = GlassesSettings.DEFAULT_THICKNESS
var glasses_lenses: String = GlassesSettings.DEFAULT_LENSES
var glasses_frame: String = GlassesSettings.DEFAULT_FRAME
var glasses_lens: String = GlassesSettings.DEFAULT_LENS
## A mask: the character's own values (MaskSettings): a style ("none" for no mask); for the full-face mask a texture
## (plain, hockey, or one of the game file's painted textures by name) and a color; for a gas mask one of the
## game file's gas mask palettes, by name ("" = the first).
var mask: String = MaskSettings.NONE
var mask_texture: String = MaskSettings.DEFAULT_TEXTURE
var mask_color: String = MaskSettings.DEFAULT_COLOR
var mask_palette: String = ""
## Clothing worn: Array of {"item": id, "palette": name, "symbols": {place: icon}, "open": how it is worn}, in the order
## put on ("symbols" and "open" only where it has some: ClothSymbols.entry).
var worn: Array = []
## What it holds in each hand: a held item's id ("" = nothing) and its palette ("" = the item's first).
var right_hand_id: String = ""
var right_hand_palette: String = ""
var left_hand_id: String = ""
var left_hand_palette: String = ""
## What it carries at each carry spot (HeldItemShape.SPOTS): a held item's id ("" = nothing) and its palette.
var left_hip_id: String = ""
var left_hip_palette: String = ""
var right_hip_id: String = ""
var right_hip_palette: String = ""
var back_id: String = ""
var back_palette: String = ""

## The fields kept in the file as words, in this order: the fields above but id, which is the file's key, the body's
## values (body_type, body_build, body_short, body_child: two numbers and two yes or nos), its scale and eye size
## (numbers), whether it has long lashes (a yes or no), its beard's hang and tip (numbers) and what is worn (a list).
const FIELDS: Array[String] = ["name", "head_shape", "ears", "skin_tone", "hair_color", "eye_color", "age_lines", "muscle", "genitals", "eye_set_id", "eye_palette",
	"brow_hair", "lids", "mouth", "cut_top", "cut_sides", "cut_back", "cut_nape", "hair_front", "hair_locks", "hair_back", "hair_on_top",
	"hair_tie", "mustache", "mustache_shape", "sideburns", "goatee", "cheeks", "accessory_id",
	"accessory_palette", "right_hand_id", "right_hand_palette", "left_hand_id", "left_hand_palette", "left_hip_id",
	"left_hip_palette", "right_hip_id", "right_hip_palette", "back_id", "back_palette", "glasses", "glasses_thickness",
	"glasses_lenses", "glasses_frame", "glasses_lens", "mask", "mask_texture", "mask_color", "mask_palette"]

## The hands, as [id field, palette field, side] (RegionMap's sides: "R" the figure's right).
const HANDS := [["right_hand_id", "right_hand_palette", "R"], ["left_hand_id", "left_hand_palette", "L"]]
## The carry spots, as [id field, palette field, spot] (HeldItemShape.SPOTS).
const CARRIED := [["left_hip_id", "left_hip_palette", "hip_L"], ["right_hip_id", "right_hip_palette", "hip_R"],
	["back_id", "back_palette", "back"]]


static func create(p_id: String, p_name: String) -> CharacterDef:
	var c := CharacterDef.new()
	c.id = p_id
	c.name = p_name
	return c


## The shape at this character's front (LowpolySkin.GENITALS): what its own value comes to on its body type. None on
## a child, always.
func genitals_kind() -> String:
	return LowpolySkin.NO_SHAPE if body_child else LowpolySkin.genitals_of(genitals, body_type)


## What the assembler builds this character from, against a game file. Anything the game file no longer has is left
## out (an item) or falls back (a palette to the item's first; an eye set to the game file's first, by the
## assembler), so a character never fails to build because something it wore was deleted.
func make_request(game_file: GameFile) -> CharacterRequest:
	var request := CharacterRequest.make(body_id, head_shape, game_file)
	request.scale = scale
	request.ears = ears
	request.skin_tone = skin_tone
	request.hair_color = hair_color
	request.eye_color = eye_color
	request.eye_size = eye_size
	request.long_lashes = long_lashes
	request.age_lines = LowpolyAge.NONE if body_child else LowpolyAge.clean(age_lines)   # a child has none; its value is kept
	request.muscle = LowpolySkin.clean(muscle)
	request.genitals = genitals_kind()
	var eyes := _eyes(game_file)
	request.eye_set_id = eyes.id if eyes != null else ""
	request.eye_palette = (eye_palette if eyes.palettes.has(eye_palette) else eyes.first_palette()) \
		if eyes != null else ""
	request.lids = lids
	request.mouth = mouth
	if GameColors.is_hair(brow_hair):
		request.brow_color = GameColors.brow_from_hair(GameColors.hair_color(brow_hair))
	request.worn = live_worn(game_file)
	var features: Array = []
	request.hair = hair()
	request.hair_tie = hair_tie if GameColors.has(hair_tie) else HairSettings.DEFAULT_TIE    # not magenta
	request.facial = {} if body_child else facial()        # a child has none; its values are kept (LowpolyAssembler)
	request.mustache_shape = FacialHairSettings.clean_shape(mustache_shape) if request.facial.has("mustache") \
		else FacialHairSettings.DEFAULT_SHAPE
	request.beard_hang = 0 if body_child else clampi(beard_hang, 0, FacialHairSettings.HANG_MAX)
	request.beard_tip = FacialHairSettings.drawn_tip(request.facial, beard_tip) if request.beard_hang > 0 \
		else FacialHairSettings.DEFAULT_TIP                  # spreading from the chin is drawn blunt
	request.glasses = glasses_settings()
	request.mask = mask_settings(game_file)
	if not request.mask.is_empty():
		request.hair = HairSettings.clean(request.hair, true)    # no bangs or spikes under a mask
	for pair in [[accessory_id, accessory_palette]]:
		var it := game_file.item(String(pair[0])) if not String(pair[0]).is_empty() else null
		if it != null and it.is_feature():
			var wanted := String(pair[1])
			features.append({"item": it.id, "palette": wanted if it.has_palette(wanted) else it.first_palette()})
	request.features = features
	var held: Array = []
	for hand in HANDS:
		var it2 := game_file.item(String(get(hand[0]))) if not String(get(hand[0])).is_empty() else null
		if it2 != null and it2.is_held():
			var wanted2 := String(get(hand[1]))
			held.append({"item": it2.id, "palette": wanted2 if it2.has_palette(wanted2) else it2.first_palette(),
				"side": String(hand[2])})
	request.held = held
	var carried: Array = []
	for spot in CARRIED:
		var it3 := game_file.item(String(get(spot[0]))) if not String(get(spot[0])).is_empty() else null
		if it3 != null and it3.is_held():
			var wanted3 := String(get(spot[1]))
			carried.append({"item": it3.id, "palette": wanted3 if it3.has_palette(wanted3) else it3.first_palette(),
				"spot": String(spot[2])})
	request.carried = carried
	return request


## Its glasses as the figure is asked for them (GlassesSettings.clean): {} for none.
func glasses_settings() -> Dictionary:
	return GlassesSettings.clean({"style": glasses, "thickness": glasses_thickness, "lenses": glasses_lenses,
		"frame": glasses_frame, "lens": glasses_lens})


## Its mask as the figure is asked for it (MaskSettings.clean): {} for none. Against a game file, a painted texture
## comes with its paint and a gas mask with its palette's colors (a texture the game file does not have is plain; a
## palette it does not have, its first); without one, as if the game file had neither.
func mask_settings(game_file: GameFile = null) -> Dictionary:
	var raw := {"style": mask, "texture": mask_texture, "color": mask_color}
	if game_file != null:
		if game_file.mask_textures.has(mask_texture):
			raw["paint"] = game_file.mask_textures[mask_texture]
		var palette := game_file.gas_palette_for(mask_palette)
		if not palette.is_empty():
			raw["palette"] = game_file.gas_palettes[palette]
	return MaskSettings.clean(raw)


## The gas mask palette it is drawn in against a game file: its own, or the game file's first ("" with none at all).
func used_gas_palette(game_file: GameFile) -> String:
	return game_file.gas_palette_for(mask_palette)


## The texture it is drawn in against a game file: its own, or plain if it is neither built in nor the game file's.
func used_mask_texture(game_file: GameFile) -> String:
	return mask_texture if mask_texture in MaskSettings.BUILT_IN_TEXTURES or game_file.mask_textures.has(mask_texture) \
		else MaskSettings.DEFAULT_TEXTURE


## Its hair as it was chosen (HairSettings.chosen): every value, whether or not it applies.
func hair_chosen() -> Dictionary:
	var out := {}
	for key in HairSettings.KEYS:
		out[key] = String(get(key))
	return HairSettings.chosen(out)


## Its hair as the figure is asked for it (HairSettings.clean): every value, what does not apply left out.
func hair() -> Dictionary:
	return HairSettings.clean(hair_chosen())


## Set its hair to these values (a stock style's, say); a value not given is "none".
func set_hair(values: Dictionary) -> void:
	var v := HairSettings.chosen(values)
	for key in HairSettings.KEYS:
		set(key, String(v[key]))


## Its facial hair, the character's own values: {area: length}, the areas that have none left out. A child keeps
## them and is drawn with none (make_request).
func facial() -> Dictionary:
	return FacialHairSettings.clean({"mustache": mustache, "sideburns": sideburns, "goatee": goatee, "cheeks": cheeks})


## The eye set it is drawn with: its own, or the game file's first if the game file lacks it (null with none at all).
func _eyes(game_file: GameFile) -> EyeSet:
	var eyes := game_file.eye_set(eye_set_id)
	return eyes if eyes != null else game_file.eye_set(game_file.first_eye_set_id())


## The same character with every choice as it resolves against the game file: the eye set and palettes it is
## drawn in, and only the items the game file has. Two characters that resolve the same look the same.
func resolved(game_file: GameFile) -> CharacterDef:
	var r := duplicate_as(id, name)
	var request := make_request(game_file)
	r.eye_set_id = request.eye_set_id
	r.eye_palette = request.eye_palette
	r.worn = request.worn
	for part in FacialHairSettings.PARTS:
		r.set(part, String(request.facial.get(part, FacialHairSettings.NONE)))
	r.mustache_shape = request.mustache_shape            # the usual one while there is no mustache
	r.age_lines = request.age_lines                      # none, if it was none of the ages, and none on a child
	r.muscle = request.muscle                            # none, if it was neither
	r.genitals = request.genitals                        # the kind drawn: "same as body type" and that kind look the same
	r.beard_hang = request.beard_hang
	r.beard_tip = request.beard_tip                      # the usual one while no beard hangs
	for key in HairSettings.KEYS:                        # the hair as built: what does not apply is not there
		r.set(key, String(request.hair[key]))
	if request.hair["hair_back"] != "ponytail" or not GameColors.has(r.hair_tie):
		r.hair_tie = HairSettings.DEFAULT_TIE              # a tie that is not worn, or in no color of the game's
	for slot in [["accessory_id", "accessory_palette"]]:
		var found := false
		for f in request.features:
			if String((f as Dictionary)["item"]) == String(r.get(slot[0])):
				r.set(slot[1], String((f as Dictionary)["palette"]))
				found = true
		if not found:
			r.set(slot[0], "")
			r.set(slot[1], "")
	for hand in HANDS:
		var found2 := false
		for h in request.held:
			if String((h as Dictionary)["side"]) == String(hand[2]):
				r.set(hand[1], String((h as Dictionary)["palette"]))
				found2 = true
		if not found2:
			r.set(hand[0], "")
			r.set(hand[1], "")
	for spot in CARRIED:
		var found3 := false
		for c in request.carried:
			if String((c as Dictionary)["spot"]) == String(spot[2]):
				r.set(spot[1], String((c as Dictionary)["palette"]))
				found3 = true
		if not found3:
			r.set(spot[0], "")
			r.set(spot[1], "")
	if not GameColors.is_hair(r.brow_hair):
		r.brow_hair = ""
	if r.body_short:
		r.body_build = 50                                  # a short body has no build: whatever is kept under it does not show
	if r.body_child:                                     # nor are a child's body type, build, short, muscle lines
		r.body_type = 50                                   # and genitals: a child has none, whatever is kept under it
		r.body_build = 50
		r.body_short = false
		r.muscle = LowpolySkin.NONE
	r.mask_texture = used_mask_texture(game_file)
	r.mask_palette = used_gas_palette(game_file)
	return r


## Whether two characters look the same against a game file (the id and name aside).
func looks_like(other: CharacterDef, game_file: GameFile) -> bool:
	if other == null:
		return false
	var a := resolved(game_file).to_json()
	var b := other.resolved(game_file).to_json()
	a.erase("name")
	b.erase("name")
	return a == b


## The clothing worn that the game file still has, each in a palette it has.
func live_worn(game_file: GameFile) -> Array:
	var out: Array = []
	for entry in worn:
		var e: Dictionary = entry
		var it := game_file.item(String(e.get("item", "")))
		if it == null or it.is_feature():
			continue
		var wanted := String(e.get("palette", ""))
		out.append(ClothSymbols.entry(it.id, wanted if it.has_palette(wanted) else it.first_palette(), ClothSymbols.placed_on(it, e.get("symbols")), ClothWear.way_of(it.in_version(String(e.get("version", ""))), e.get("open")),
			it.version_worn(e)))
	return out


## Whether it wears, has, holds or carries this item: as clothing, as a feature, in a hand or at a carry spot.
func uses_item(item_id: String) -> bool:
	if item_id in [accessory_id, right_hand_id, left_hand_id, left_hip_id, right_hip_id, back_id]:
		return true
	for entry in worn:
		if String((entry as Dictionary).get("item", "")) == item_id:
			return true
	return false


## Take an item off: out of the clothes, out of its feature slot, out of its hand, or off its carry spot.
func drop_item(item_id: String) -> void:
	for i in range(worn.size() - 1, -1, -1):
		if String((worn[i] as Dictionary).get("item", "")) == item_id:
			worn.remove_at(i)
	if accessory_id == item_id:
		accessory_id = ""
		accessory_palette = ""
	if right_hand_id == item_id:
		right_hand_id = ""
		right_hand_palette = ""
	if left_hand_id == item_id:
		left_hand_id = ""
		left_hand_palette = ""
	for spot in CARRIED:
		if String(get(spot[0])) == item_id:
			set(spot[0], "")
			set(spot[1], "")


## The slots that hold one item and its palette, as [id field, palette field].
const SLOTS := [["accessory_id", "accessory_palette"],
	["right_hand_id", "right_hand_palette"], ["left_hand_id", "left_hand_palette"], ["left_hip_id", "left_hip_palette"],
	["right_hip_id", "right_hip_palette"], ["back_id", "back_palette"]]


## One of an item's palettes has a new name: whatever of this character's was in it still is. `was_first`: it was the
## palette a wearer that names none is drawn in, so those name the new one too.
func rename_palette(item_id: String, old_name: String, new_name: String, was_first: bool = false) -> void:
	for entry in worn:
		var e: Dictionary = entry
		if String(e.get("item", "")) == item_id:
			var now := String(e.get("palette", ""))
			if now == old_name or (was_first and now.is_empty()):
				e["palette"] = new_name
	for slot in SLOTS:
		if String(get(slot[0])) == item_id:
			var now2 := String(get(slot[1]))
			if now2 == old_name or (was_first and now2.is_empty()):
				set(slot[1], new_name)


func to_json() -> Dictionary:
	var out := {}
	for field in FIELDS:
		out[field] = String(get(field))
	out["body_type"] = body_type
	out["body_build"] = body_build
	out["body_short"] = body_short
	out["body_child"] = body_child
	out["scale"] = scale
	out["eye_size"] = eye_size
	out["long_lashes"] = long_lashes
	out["beard_hang"] = beard_hang
	out["beard_tip"] = beard_tip
	var clothes: Array = []
	for entry in worn:
		var e: Dictionary = entry
		clothes.append(ClothSymbols.entry(String(e.get("item", "")), String(e.get("palette", "")), e.get("symbols"), e.get("open"), e.get("version")))
	out["worn"] = clothes
	return out


static func from_json(p_id: String, data: Dictionary) -> CharacterDef:
	var c := CharacterDef.new()
	c.id = p_id
	for field in FIELDS:
		if data.has(field) and data[field] is String:
			c.set(field, String(data[field]))
	if LowpolyLibrary.FORMER_HEADS.has(c.head_shape):                             # a head that was replaced (2026-12: the oval)
		c.head_shape = String(LowpolyLibrary.FORMER_HEADS[c.head_shape])
	if not data.has("mask_texture") and data.get("mask_pattern") is String:      # before version 13: its "pattern"
		c.mask_texture = String(data["mask_pattern"])
	if data.get("body_id") is String:                                             # before version 15: a body by name
		c.body_id = String(data["body_id"])
	if data.get("body_type") is float or data.get("body_type") is int:
		c.body_type = clampi(int(data["body_type"]), 0, 100)
	if data.get("body_build") is float or data.get("body_build") is int:
		c.body_build = clampi(int(data["body_build"]), 0, 100)
	if data.get("body_short") is bool:
		c.body_short = bool(data["body_short"])
	if data.get("body_child") is bool:                                           # version 26; before it, no
		c.body_child = bool(data["body_child"])
	if data.get("scale") is float or data.get("scale") is int:                    # version 16; before it, 0
		c.scale = clampi(int(data["scale"]), -LowpolyAssembler.SCALE_STEPS, LowpolyAssembler.SCALE_STEPS)
	if data.get("eye_size") is float or data.get("eye_size") is int:              # version 17; before it, 0
		c.eye_size = clampi(int(data["eye_size"]), LowpolyFace.EYE_STEPS[0], LowpolyFace.EYE_STEPS[1])
	if data.get("long_lashes") is bool:                                           # version 19; before it, no
		c.long_lashes = bool(data["long_lashes"])
	if data.get("beard_hang") is float or data.get("beard_hang") is int:          # version 21; before it, none (or
		c.beard_hang = clampi(int(data["beard_hang"]), 0, FacialHairSettings.HANG_MAX)   # a long beard item: Game file)
	if data.get("beard_tip") is float or data.get("beard_tip") is int:
		c.beard_tip = clampi(int(data["beard_tip"]), 0, FacialHairSettings.TIP_MAX)
	if c.name.is_empty():
		c.name = p_id
	var clothes: Variant = data.get("worn", [])
	if clothes is Array:
		for entry in clothes:
			if entry is Dictionary:
				c.worn.append(ClothSymbols.entry(String((entry as Dictionary).get("item", "")), String((entry as Dictionary).get("palette", "")),
					(entry as Dictionary).get("symbols"), (entry as Dictionary).get("open"), (entry as Dictionary).get("version")))
	return c


func duplicate_as(p_id: String, p_name: String) -> CharacterDef:
	var c := CharacterDef.from_json(p_id, to_json())
	c.name = p_name
	return c


## Whether two characters are the same character, the id aside.
func same_as(other: CharacterDef) -> bool:
	return other != null and to_json() == other.to_json()
