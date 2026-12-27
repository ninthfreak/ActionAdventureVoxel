@tool
class_name LowpolySkin
extends RefCounted

## Skin marks (owner, 2026-12: "We should add belly buttons, nipples, and similar details to the character skins for
## when they are wearing partially revealing clothing. Some very slight muscle definition could be added here. I don't
## want them as 3d body mesh details, just part of the texture on top"; and "Body age marks similar to the face also
## wouldn't be a bad addition"). lowpoly/skin.py holds the same rule, and says what is drawn and how;
## tests/test_lowpoly.gd holds the two together.
##
## In short. ONE SKIN FOR EVERY BODY TYPE (owner: "Ideally I'd like a single skin that works on all body types"):
## nothing here asks whether a chest is a bust or flat. Everyone has a belly button and two nipples, a patch of
## pubic hair in the character's own hair color and, at the back, a dot low between the cheeks (those two for a gag,
## owner: "If they are ever exposed in the game, I'd put a blurring effect over them ... But there needs to be
## something to blur, to make the visual humor work"; the blur is the game's, nothing here draws it); a character's
## muscle lines (MUSCLE: none or slight) add the collarbones and a short line down the middle of the chest, with the
## spine and shoulder blades on the back; a senior's or an elderly character's age lines (LowpolyAge) reach the
## belly and the knees; a child has the belly button alone, and its underpants (below). A mark is a flat shape (a strip that
## tapers, or a small disc) worked out in a view of the body from the front or the back and laid on the body's bare
## skin as it is drawn, each piece in its triangle's plane, LIFT toward the viewer: where a garment has claimed the
## skin there is no mark. It is placed from the body's own bands, widths and chest patches (frame), and each corner
## follows the parts its triangle's corners follow, so it bends with the body; where they move differently it
## stands further off the skin (STAND). The color is the skin's, darker (SHADES; an age mark has the face's age
## color, the patch of hair the character's hair color). A mark is lit by the way its own triangle faces, not by
## the rounded shading of the skin round it: on skin that faces down it would be darker than its color, so none is
## put there (no line under a chest).
##
## THE SHAPE AT THE FRONT (genitals) is the one thing here that is not flat (owner, 2026-12: "There should probably
## be a tacked on shape for genitals, one masculine (penis and testicles) and one feminine (pubic mound, slightly
## raised, with line in the middle.) Again, doesn't have to be detailed, just for something to be behind the blur").
## Which one is the character's own, not the body type's (owner: "B, with a "none" choice"): CharacterDef.genitals
## is one of GENITALS_CHOICES and starts as "the same as the body type"; what is drawn is a kind, one of GENITALS
## (genitals_of). Masculine is a shaft hanging in front of a rounder shape (MASC, 66 triangles; 1.3 times the first
## mock-up, owner: "The male part should probably be larger"), feminine a low mound with a line down its middle
## (FEM, 52). Real polygons in the skin's color, placed from the hips band and the body's own skin at the middle
## (depth), every corner on the pelvis alone, their corners shared so that the rig shades them round. Shown only
## where a disc of skin at the middle (ROOT) is bare, BARE of it at least: anything worn over the hips has that
## skin, and the shape is not there. Never on a child. An archetype rolls it (Archetype.GENITALS_UNSAID).
##
## A CHILD'S UNDERPANTS (owner, 2026-12: "we can go ahead and add brief style underpants as a permanent part of the
## child skin"). Not a mark and not a shape: the child's own skin, in another color. The four regions of its hips
## (BRIEFS; from the hips' top down to the fold of each leg, lower in the middle than at the sides, which is the cut
## of a brief) are the game's white (BRIEFS_COLOR) from the start (LowpolyFigure.make), where anyone else's are the
## skin's color: the body's own polygons, rounded and bending as the body does, at no cost in triangles. They are not
## an item: nothing wears them, nothing takes them off, no character or archetype holds a value for them, and
## trousers or a skirt cover them as they cover skin. Nobody but a child has them.

const NONE := "none"
const SLIGHT := "slight"
## A character's muscle lines: the names a file keeps.
const MUSCLE: Array[String] = ["none", "slight"]
const WORDS := {"none": "None", "slight": "Slight"}
## A mark's color: the skin's, times these.
const SHADES := {"navel": [0.62, 0.52, 0.50], "nipple": [0.70, 0.55, 0.55], "line": [0.78, 0.72, 0.70],
	"faint": [0.84, 0.79, 0.77]}
const THICK := LowpolyAge.THICK     ## a line of weight 1, across at its widest
const LIFT := LowpolyAge.LIFT       ## how far a mark stands off the skin, toward the viewer
const FACING := LowpolyAge.FACING   ## a triangle of the skin takes a mark only where it faces the view at least this much
const STAND := 1.5                  ## how much further off the skin a mark stands where the skin bends under it (_laid)
const MOST_PARTS := 4               ## the parts one corner can follow (LowpolyRig: four bones a corner)
const TORSO: Array[String] = ["hips", "waist", "belly", "lower_chest", "upper_chest", "collar"]   ## from the bottom
const LEG: Array[String] = ["knee", "lower_thigh"]                 ## the leg's bands that take a mark
const NAVEL := [15.45, 0.21, 1.45]  ## the belly button: its height, its half width, how much taller than wide
const NIPPLE := 0.33                ## a nipple's radius
## The patch of pubic hair: its corners (share of the torso's half width, height on the average body; in turn),
## anticlockwise.
const HAIR_PATCH := [-0.05, 10.95, 0.05, 10.95, 0.17, 11.35, 0.25, 11.8, 0.22, 12.15, -0.22, 12.15, -0.25, 11.8, -0.17, 11.35]
const BACK_DOT := [10.75, 0.17, 1.25]  ## the dot between the cheeks: its height, its half width, how much taller than wide
const SIDES := 8                    ## the corners of a disc
## A mark's polygons are this piece, with this role (LowpolyFigure.polygons).
const PIECE := "mark"
const ROLE := "mark"
## The shape at the front (see the top): the names it is built from.
const NO_SHAPE := "none"
const MASCULINE := "masculine"
const FEMININE := "feminine"
const GENITALS: Array[String] = ["none", "masculine", "feminine"]
## A character's own value has one more, the one it starts with: the masculine shape on a body type above the
## middle, the feminine one otherwise (genitals_of). The names a file keeps, and what the editor calls them.
const AS_BODY := "body"
const GENITALS_CHOICES: Array[String] = ["body", "masculine", "feminine", "none"]
const GENITALS_WORDS := {"body": "Same as body type", "masculine": "Masculine", "feminine": "Feminine", "none": "None"}
const ROOT := [10.6, 0.45]          ## the skin a shape hangs from: a disc at the middle (its height, its radius) ...
const BARE := 0.98                  ## ... of which at least this share must be bare skin, or the shape is not there
const PELVIS := "pelvis"            ## the part a shape follows
## The masculine shape: a shaft hanging in front of a rounder shape. Heights are the average body's; depths are from
## the skin at the middle, at `top` (less is further forward).
##   round        the rounder shape's middle: behind the skin, below the top; half its width, height, depth
##   round_rings  its rings: above its middle (a share of half its height), its size against the widest
##   shaft        half its width, half its depth, its length; the depth of its top and of its end
##   shaft_rings  its rings: how far along, its size
const MASC := {"top": 10.9, "sides": 6, "round": [0.30, 1.30, 0.988, 0.65, 0.676],
	"round_rings": [[0.62, 0.72], [0.0, 1.0], [-0.62, 0.74]], "shaft": [0.468, 0.442, 1.586, 0.05, -0.506],
	"shaft_rings": [[0.0, 1.0], [0.86, 0.94], [0.97, 0.6]]}
## The feminine shape: a low mound in the hollow under the hips' front, with a line down its middle.
##   rows    height, half width, how far the middle stands out
##   line    half its width, how deep it lies in the mound
##   sink    how far under the skin the mound's rim is
##   reach   the rim is at most this far behind the middle's own line
##   base    the middle's own line runs straight through the skin at these two heights
##   round   how far from the middle toward the rim the corner between them stands back
##   end     the point that closes the bottom: its height; behind the middle's line at this height, by this much
##   inside  a point inside the body, for telling which way a polygon faces: its height, behind the middle's line
const FEM := {"rows": [[10.95, 1.25, 0.0], [10.62, 1.10, 0.26], [10.28, 0.85, 0.36], [9.96, 0.50, 0.32], [9.72, 0.16, 0.12]],
	"line": [0.075, 0.07], "sink": 0.10, "reach": 0.6, "base": [10.95, 10.2], "round": 0.25, "end": [9.55, 9.6, 0.25],
	"inside": [10.3, 1.0]}
## A child's underpants: these regions of its skin, in this one of the game's colors (see the top).
const BRIEFS: Array[String] = ["hips.L.F", "hips.R.F", "hips.L.B", "hips.R.B"]
const BRIEFS_COLOR := "white"
const CX := 12.0
const CY := 12.0


## One of MUSCLE; anything else is none.
static func clean(muscle: String) -> String:
	return muscle if MUSCLE.has(muscle) else NONE


## Muscle lines in words: "Slight", "None".
static func words(muscle: String) -> String:
	return String(WORDS[clean(muscle)])


## One of GENITALS; anything else is none.
static func clean_genitals(kind: String) -> String:
	return kind if GENITALS.has(kind) else NO_SHAPE


## One of GENITALS_CHOICES, a character's own value; anything else is the one a character starts with.
static func clean_choice(choice: String) -> String:
	return choice if GENITALS_CHOICES.has(choice) else AS_BODY


## The shape a body type has when the character's value says "same as body type": the masculine one above the
## middle (0 feminine to 100 masculine, as CharacterDef.body_type), the feminine one otherwise.
static func by_body_type(body_type: int) -> String:
	return MASCULINE if body_type > 50 else FEMININE


## The shape a character's value gives on its body type: one of GENITALS.
static func genitals_of(choice: String, body_type: int) -> String:
	choice = clean_choice(choice)
	return by_body_type(body_type) if choice == AS_BODY else choice


## A character's value in words: "Same as body type", "Masculine", "Feminine", "None".
static func genitals_words(choice: String) -> String:
	return String(GENITALS_WORDS[clean_choice(choice)])


## A mark's color: the skin's, darker, rounded as Python rounds (half to even).
## The regions of this body's skin that are its underpants: BRIEFS on a child, none on anyone else.
static func briefs(body: LowpolyLibrary.Body) -> Array[String]:
	if body != null and body.child:
		return BRIEFS
	return []


static func color(skin: Color, shade: String) -> Color:
	var k: Array = SHADES[shade]
	return Color8(LowpolyFace._round_even(skin.r8 * float(k[0])), LowpolyFace._round_even(skin.g8 * float(k[1])),
		LowpolyFace._round_even(skin.b8 * float(k[2])))


# ------------------------------------------------------------------------------------ placed from the body ---

## A number to six places, as numpy rounds (half to even).
static func _round6(x: float) -> float:
	var s := x * 1e6
	var f := floorf(s)
	var d := s - f
	if d > 0.5 or (d == 0.5 and fmod(f, 2.0) != 0.0):
		f += 1.0
	return f / 1e6


## What marks are placed from on this body:
##   bands    {band: [bottom, top]} at this body's heights
##   average  the same on the average body (the region table's rows as heights)
##   widths   the torso's half width where its bands meet, from the bottom of the hips up (one more than TORSO)
##   tip      the tip of the left chest patch: [out from the middle, depth, height]; empty on a body with no patch
##   knee     the left knee: [its middle out from the body's middle, its half width]
##   child    whether this is the child's body
static func frame(body: LowpolyLibrary.Body, regions: RegionMap) -> Dictionary:
	var average := {}
	for name in TORSO + LEG:
		var band := regions.band(name)
		average[name] = PackedFloat64Array([float(band.z0), float(band.z1 + 1)])
	var levels := PackedFloat64Array([body.heights64[TORSO[0]][0]])
	for name in TORSO:
		levels.append(body.heights64[name][1])
	var widths := PackedFloat64Array()
	widths.resize(levels.size())
	widths.fill(0.0)
	# the tip: the corner that the most polygons of the left patch share (its innermost ring is triangles round it)
	var count := {}                     # a corner to six places, as text -> [how many polygons, x, y, z]
	var knee_lo := INF
	var knee_hi := -INF
	for q in body.polygons:
		var region := String(q["region"])
		var band := RegionMap.key_band(region)
		var left := RegionMap.key_side(region) == RegionMap.SIDE_LEFT
		var corners: PackedInt32Array = q["corners"]
		var skin := String(q["piece"]) == "skin"
		for k in corners:
			var x := body.points64[3 * k]
			var y := body.points64[3 * k + 1]
			var z := body.points64[3 * k + 2]
			if skin and TORSO.has(band):
				for i in levels.size():
					if absf(z - levels[i]) < 1e-6:
						widths[i] = maxf(widths[i], absf(x - CX))
			if skin and band == "knee" and left:
				knee_lo = minf(knee_lo, x - CX)
				knee_hi = maxf(knee_hi, x - CX)
			if left and String(q["patch"]) == "bust":
				var at := [_round6(x), _round6(y), _round6(z)]
				var key := "%.6f %.6f %.6f" % at
				if not count.has(key):
					count[key] = [0, at[0], at[1], at[2]]
				count[key][0] += 1
	var tip := PackedFloat64Array()
	if not count.is_empty():
		var best := 0
		for key in count:
			best = maxi(best, int(count[key][0]))
		var least: Array = []
		for key in count:
			var c: Array = count[key]
			if int(c[0]) == best and (least.is_empty() or _before(c, least)):
				least = c
		tip = PackedFloat64Array([float(least[1]) - CX, float(least[2]), float(least[3])])
	return {"bands": body.heights64, "average": average, "widths": widths, "tip": tip,
		"knee": [0.5 * (knee_lo + knee_hi), 0.5 * (knee_hi - knee_lo)], "child": body.child}


## Whether one counted corner ([n, x, y, z]) comes before another: by x, then y, then z.
static func _before(a: Array, b: Array) -> bool:
	for i in [1, 2, 3]:
		if float(a[i]) != float(b[i]):
			return float(a[i]) < float(b[i])
	return false


## The band of the average body that a height is in (the first or the last of `names` past their ends).
static func _band(fr: Dictionary, z: float, names: Array[String]) -> String:
	for name in names:
		if z <= float(fr["average"][name][1]):
			return name
	return names[-1]


## Where a height on the average body is on this one: the same band, the same share of the way up it.
static func height(fr: Dictionary, z: float, names: Array[String] = TORSO) -> float:
	var name := _band(fr, z, names)
	var lo: float = fr["average"][name][0]
	var hi: float = fr["average"][name][1]
	var a: float = fr["bands"][name][0]
	var b: float = fr["bands"][name][1]
	return a + (z - lo) / (hi - lo) * (b - a)


## The torso's half width at a height on the average body: straight between the widths where its bands meet.
static func width(fr: Dictionary, z: float) -> float:
	var name := _band(fr, z, TORSO)
	var i := TORSO.find(name)
	var lo: float = fr["average"][name][0]
	var hi: float = fr["average"][name][1]
	var t := minf(maxf((z - lo) / (hi - lo), 0.0), 1.0)
	var w: PackedFloat64Array = fr["widths"]
	return w[i] + t * (w[i + 1] - w[i])


## Points (share of the half width, height on the average body; in turn) flat in the view.
static func _torso(fr: Dictionary, points: PackedFloat64Array, side: int = 1) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for i in points.size() / 2:
		out.append(side * points[2 * i] * width(fr, points[2 * i + 1]))
		out.append(height(fr, points[2 * i + 1]))
	return out


## Points (share of the knee's half width from its middle, height on the average body) flat in the view.
static func _knee(fr: Dictionary, points: PackedFloat64Array, side: int = 1) -> PackedFloat64Array:
	var c := float(fr["knee"][0])
	var h := float(fr["knee"][1])
	var out := PackedFloat64Array()
	for i in points.size() / 2:
		out.append(side * (c + points[2 * i] * h))
		out.append(height(fr, points[2 * i + 1], LEG))
	return out


## From one point to another, bowed down by `sag` in the middle (up, if it is less than nothing).
static func _arc(u0: float, z0: float, u1: float, z1: float, sag: float, n: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for k in n:
		var t := float(k) / (n - 1)
		out.append(u0 + (u1 - u0) * t)
		out.append(z0 + (z1 - z0) * t - sag * 4.0 * t * (1.0 - t))
	return out


## A disc flat in the view, anticlockwise: SIDES corners round (x, z), `tall` times as tall as wide.
static func _disc(x: float, z: float, r: float, tall: float = 1.0) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for k in SIDES:
		var a := 2.0 * PI * (k + 0.5) / SIDES
		out.append(x + r * cos(a))
		out.append(z + tall * r * sin(a))
	return out


## What is drawn on this body's skin (frame), each mark flat in its view, in the order they are laid:
## [view ("front" or "back"), kind ("disc": the points are its corners; "strip": a line through the points, tapering
## to a point at both ends), points (across, height; in turn), weight (a strip's width against THICK), shade (one of
## SHADES; "age": the face's age color for the character's age; or "hair": the character's hair color)].
static func marks(fr: Dictionary, muscle: String = NONE, age: String = LowpolyAge.NONE) -> Array:
	muscle = clean(muscle)
	age = LowpolyAge.clean(age)
	var out: Array = []
	out.append(["front", "disc", _disc(0.0, height(fr, float(NAVEL[0])), float(NAVEL[1]), float(NAVEL[2])), 1.0, "navel"])
	var tip: PackedFloat64Array = fr["tip"]
	if bool(fr["child"]) or tip.is_empty():
		return out
	var old := age == "senior" or age == "elderly"
	for side in [1, -1]:
		out.append(["front", "disc", _disc(side * tip[0], tip[2], NIPPLE), 1.0, "nipple"])
	out.append(["front", "disc", _torso(fr, PackedFloat64Array(HAIR_PATCH)), 1.0, "hair"])
	out.append(["back", "disc", _disc(0.0, height(fr, float(BACK_DOT[0])), float(BACK_DOT[1]), float(BACK_DOT[2])), 1.0, "navel"])
	if muscle == SLIGHT:
		for side in [1, -1]:                                         # the collarbones
			out.append(["front", "strip", _torso(fr, PackedFloat64Array([0.12, 23.72, 0.34, 23.52, 0.60, 23.60, 0.80, 23.88]), side),
				1.0, "line"])
		out.append(["front", "strip", _torso(fr, PackedFloat64Array([0.0, 22.6, 0.0, 21.4, 0.0, 20.2])), 0.8, "faint"])   # down the middle of the chest
		out.append(["back", "strip", _torso(fr, PackedFloat64Array([0.0, 23.0, 0.0, 19.5, 0.0, 16.0, 0.0, 14.4])), 1.0, "line"])
		for side in [1, -1]:                                         # the shoulder blades
			out.append(["back", "strip", _torso(fr, PackedFloat64Array([0.29, 22.7, 0.46, 21.6, 0.57, 20.3, 0.56, 19.3]), side),
				0.95, "faint"])
	if old:
		var elderly := age == "elderly"
		out.append(["front", "strip", _torso(fr, _arc(-0.48, 16.35, 0.48, 16.35, 0.22, 7)), 1.0, "age"])
		if elderly:
			out.append(["front", "strip", _torso(fr, _arc(-0.65, 14.55, 0.65, 14.55, 0.3, 7)), 1.0, "age"])
		for side in [1, -1]:
			for z in ([7.25, 6.83] if elderly else [7.25]):          # over each knee
				out.append(["front", "strip", _knee(fr, _arc(-0.48, z, 0.48, z, -0.18, 5), side), 0.9, "age"])
	return out


# --------------------------------------------------------------------------------------- laid on the skin ---

## A view of the body: [across, its way in] (each x, y, z). Points are seen as (across, height), from (CX, CY, 0).
static func view(kind: String) -> Array:
	if kind == "front":
		return [Vec64.v(1.0, 0.0, 0.0), Vec64.v(0.0, 1.0, 0.0)]
	return [Vec64.v(-1.0, 0.0, 0.0), Vec64.v(0.0, -1.0, 0.0)]


## The body's bare skin as it is drawn: [[a, b, c, a's shares, b's, c's, the part], ...] for each polygon of the
## torso and legs that nothing has claimed (not hidden, not a hem), a fan from its first corner; the figure's first
## `count` polygons.
static func skin_triangles(f: LowpolyFigure, count: int) -> Array:
	var out: Array = []
	for i in count:
		var q: Dictionary = f.polygons[i]
		if String(q["piece"]) != "skin" or not String(q["by"]).is_empty() or bool(q["hidden"]) or bool(q.get("hem", false)):
			continue
		var c: PackedInt32Array = q["corners"]
		for k in range(1, c.size() - 1):
			out.append([f.point64(c[0]), f.point64(c[k]), f.point64(c[k + 1]),
				f.weights[c[0]], f.weights[c[k]], f.weights[c[k + 1]], String(q["part"])])
	return out


## How differently two corners move: half of what their shares differ by, part by part (0 for the same shares, 1 for
## none in common).
static func _apart(a: Dictionary, b: Dictionary) -> float:
	var s := 0.0
	for part in a:
		s += absf(float(a[part]) - float(b.get(part, 0.0)))
	var t := 0.0
	for part in b:
		if not a.has(part):
			t += float(b[part])
	return 0.5 * (s + t)


## The triangles facing a view, each [corners flat in the view (anticlockwise), its bounds (x0, x1, z0, z1), its first
## corner, its normal (toward the viewer, one unit long), its corners' shares in the flat corners' order, how
## differently each pair of them moves (the first and second, the second and third, the third and first), its part].
static func _seen(tris: Array, origin: PackedFloat64Array, across: PackedFloat64Array, way: PackedFloat64Array) -> Array:
	var out: Array = []
	for tri in tris:
		var a: PackedFloat64Array = tri[0]
		var b: PackedFloat64Array = tri[1]
		var c: PackedFloat64Array = tri[2]
		var n := Vec64.cross(Vec64.sub(b, a), Vec64.sub(c, a))
		var ln := Vec64.norm(n)
		if ln < 1e-12 or -Vec64.dot(n, way) < FACING * ln:
			continue
		var flat := PackedFloat64Array()
		for v in [a, b, c]:
			flat.append(Vec64.dot(Vec64.sub(v, origin), across))
			flat.append((v as PackedFloat64Array)[2])
		if LowpolyFace._area(flat) < 1e-12:
			continue
		var shares: Array = [tri[3], tri[4], tri[5]]
		var turn := (flat[2] - flat[0]) * (flat[5] - flat[1]) - (flat[3] - flat[1]) * (flat[4] - flat[0])
		if turn < 0.0:
			flat = PackedFloat64Array([flat[4], flat[5], flat[2], flat[3], flat[0], flat[1]])
			shares.reverse()
		var bounds := PackedFloat64Array([minf(flat[0], minf(flat[2], flat[4])), maxf(flat[0], maxf(flat[2], flat[4])),
			minf(flat[1], minf(flat[3], flat[5])), maxf(flat[1], maxf(flat[3], flat[5]))])
		var apart := PackedFloat64Array([_apart(shares[0], shares[1]), _apart(shares[1], shares[2]), _apart(shares[2], shares[0])])
		out.append([flat, bounds, a, Vec64.div(n, ln), shares, apart, tri[6]])
	return out


## Where a point lies between a flat triangle's corners: its share of each (none less than nothing).
static func _between(x: float, z: float, flat: PackedFloat64Array) -> PackedFloat64Array:
	var d := (flat[2] - flat[0]) * (flat[5] - flat[1]) - (flat[4] - flat[0]) * (flat[3] - flat[1])
	var w1 := ((x - flat[0]) * (flat[5] - flat[1]) - (flat[4] - flat[0]) * (z - flat[1])) / d
	var w2 := ((flat[2] - flat[0]) * (z - flat[1]) - (x - flat[0]) * (flat[3] - flat[1])) / d
	return PackedFloat64Array([maxf(1.0 - w1 - w2, 0.0), maxf(w1, 0.0), maxf(w2, 0.0)])


## The parts a point of a triangle follows: its corners' shares, mixed by where it lies between them (w); at most
## MOST_PARTS, the heaviest (of two as heavy, the first by name), made to add up to one.
static func _follows(w: PackedFloat64Array, shares: Array) -> Dictionary:
	var mixed := {}
	for k in 3:
		var s: Dictionary = shares[k]
		for part in s:
			mixed[part] = float(mixed.get(part, 0.0)) + w[k] * float(s[part])
	var kept: Array = []
	for part in mixed:
		if float(mixed[part]) > 1e-9:
			kept.append([float(mixed[part]), String(part)])
	kept.sort_custom(func(a: Array, b: Array) -> bool:
		return float(a[0]) > float(b[0]) or (float(a[0]) == float(b[0]) and String(a[1]) < String(b[1])))
	kept = kept.slice(0, MOST_PARTS)
	var total := 0.0
	for e in kept:
		total += float(e[0])
	var out := {}
	for e in kept:
		out[String(e[1])] = float(e[0]) / total
	return out


## A flat piece of a mark laid on the triangles it lies over: [[corners in 3D (x, y, z in turn), the parts each
## follows, the triangle's part], ...], each in its triangle's plane, LIFT toward the viewer, facing the viewer; and
## further toward the viewer where the skin bends under it. A corner that follows a mix of its triangle's parts moves
## on a curve as they turn, the skin's own triangle stays flat between its corners, and on the inside of a bend the
## curve is under the flat: so a corner stands off by STAND times how far it is from the triangle's corners (the
## product of its shares of each two) times how differently those two move. Toward the viewer, as LIFT is, and not
## along the triangle's own normal: two pieces that meet on an edge of the skin then move alike there, and stay
## joined.
static func _laid(piece: PackedFloat64Array, seen: Array, origin: PackedFloat64Array, across: PackedFloat64Array,
		way: PackedFloat64Array) -> Array:
	var up := Vec64.v(0.0, 0.0, 1.0)
	var lo_x := INF
	var hi_x := -INF
	var lo_z := INF
	var hi_z := -INF
	for i in piece.size() / 2:
		lo_x = minf(lo_x, piece[2 * i])
		hi_x = maxf(hi_x, piece[2 * i])
		lo_z = minf(lo_z, piece[2 * i + 1])
		hi_z = maxf(hi_z, piece[2 * i + 1])
	var mirrored := Vec64.dot(Vec64.cross(across, up), way) > 0.0     # anticlockwise in the view faces away from it
	var out: Array = []
	for s in seen:
		var flat: PackedFloat64Array = s[0]
		var b: PackedFloat64Array = s[1]
		if b[0] > hi_x + 1e-9 or b[1] < lo_x - 1e-9 or b[2] > hi_z + 1e-9 or b[3] < lo_z - 1e-9:
			continue
		var cut := piece
		for k in 3:
			var j := (k + 1) % 3
			cut = LowpolyFace._clip(cut, flat[2 * k], flat[2 * k + 1], flat[2 * j], flat[2 * j + 1], true)
			if cut.size() < 6:
				break
		if cut.size() < 6:
			continue
		cut = LowpolyFace._tidy(cut)
		if cut.size() < 6 or LowpolyFace._area(cut) < 1e-7:
			continue
		var a: PackedFloat64Array = s[2]
		var nrm: PackedFloat64Array = s[3]
		var shares: Array = s[4]
		var apart: PackedFloat64Array = s[5]
		var nd := Vec64.dot(nrm, way)
		var pts: Array = []
		var follows: Array = []
		for i in cut.size() / 2:
			var base := Vec64.add(Vec64.add(origin, Vec64.mul(across, cut[2 * i])), Vec64.mul(up, cut[2 * i + 1]))
			var t := Vec64.dot(nrm, Vec64.sub(a, base)) / nd
			var w := _between(cut[2 * i], cut[2 * i + 1], flat)
			var bends := w[0] * w[1] * apart[0] + w[1] * w[2] * apart[1] + w[2] * w[0] * apart[2]
			pts.append(Vec64.add(base, Vec64.mul(way, t - LIFT - STAND * bends)))
			follows.append(_follows(w, shares))
		if mirrored:
			pts.reverse()
			follows.reverse()
		var flat3 := PackedFloat64Array()
		for p in pts:
			flat3.append_array(p)
		out.append([flat3, follows, s[6]])
	return out


# ---------------------------------------------------------------------------------- the shape at the front ---

## Every triangle of the body's own skin, whatever is worn over it: [[a, b, c], ...] (each x, y, z), a fan from each
## polygon's first corner.
static func body_triangles(body: LowpolyLibrary.Body) -> Array:
	var out: Array = []
	for q in body.polygons:
		if String(q["piece"]) != "skin":
			continue
		var c: PackedInt32Array = q["corners"]
		for k in range(1, c.size() - 1):
			out.append([Vec64.at(body.points64, c[0]), Vec64.at(body.points64, c[k]), Vec64.at(body.points64, c[k + 1])])
	return out


## How deep (y) the skin nearest the front is at (x, z); NAN where there is none.
static func depth(tris: Array, x: float, z: float) -> float:
	var best := NAN
	for tri in tris:
		var a: PackedFloat64Array = tri[0]
		var b: PackedFloat64Array = tri[1]
		var c: PackedFloat64Array = tri[2]
		var d := (b[0] - a[0]) * (c[2] - a[2]) - (c[0] - a[0]) * (b[2] - a[2])
		if absf(d) < 1e-12:
			continue
		var w1 := ((x - a[0]) * (c[2] - a[2]) - (c[0] - a[0]) * (z - a[2])) / d
		var w2 := ((b[0] - a[0]) * (z - a[2]) - (x - a[0]) * (b[2] - a[2])) / d
		if w1 < -1e-9 or w2 < -1e-9 or w1 + w2 > 1.0 + 1e-9:
			continue
		var y := a[1] + w1 * (b[1] - a[1]) + w2 * (c[1] - a[1])
		if is_nan(best) or y < best:
			best = y
	return best


## A polygon (its corners, each x, y, z) turned to face away from a point inside its shape.
static func _outward(pts: Array, inside: PackedFloat64Array) -> Array:
	var n := Vec64.cross(Vec64.sub(pts[1], pts[0]), Vec64.sub(pts[2], pts[0]))
	var mid := Vec64.v(0.0, 0.0, 0.0)
	for p in pts:
		mid = Vec64.add(mid, p)
	mid = Vec64.div(mid, float(pts.size()))
	if Vec64.dot(n, Vec64.sub(mid, inside)) > 0.0:
		return pts
	var back := pts.duplicate()
	back.reverse()
	return back


## A ring's corners round c, in the plane square to `run` (which has no part across): `a` across, `d` the other way.
static func _ring(c: PackedFloat64Array, a: float, d: float, run: PackedFloat64Array, sides: int) -> Array:
	var ln := sqrt(run[1] * run[1] + run[2] * run[2])
	var vy := run[2] / ln
	var vz := -run[1] / ln
	var out: Array = []
	for k in sides:
		var t := 2.0 * PI * (k + 0.5) / sides
		out.append(Vec64.v(c[0] + a * cos(t), c[1] + d * sin(t) * vy, c[2] + d * sin(t) * vz))
	return out


## Polygons round a run of rings (each [its middle, half its width, half its depth, the way its run goes]), four
## corners each between two rings; `first` and `last` are the points that close the ends (empty: left open, inside
## the body).
static func _lathe(rings: Array, sides: int, first: PackedFloat64Array, last: PackedFloat64Array) -> Array:
	var made: Array = []
	var mid := Vec64.v(0.0, 0.0, 0.0)
	for r in rings:
		made.append(_ring(r[0], float(r[1]), float(r[2]), r[3], sides))
		mid = Vec64.add(mid, r[0])
	mid = Vec64.div(mid, float(rings.size()))
	var out: Array = []
	for i in made.size() - 1:
		var r0: Array = made[i]
		var r1: Array = made[i + 1]
		for k in sides:
			out.append(_outward([r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]], mid))
	var ends := [[first, made[0]], [last, made[-1]]]
	for e in ends:
		var point: PackedFloat64Array = e[0]
		if point.is_empty():
			continue
		var ring: Array = e[1]
		for k in sides:
			out.append(_outward([point, ring[k], ring[(k + 1) % sides]], mid))
	return out


## [[corners, shade], ...]: the rounder shape, then the shaft over its front.
static func _masculine(fr: Dictionary, tris: Array) -> Array:
	var top := height(fr, float(MASC["top"]))
	var ys := depth(tris, CX, top)
	if is_nan(ys):
		return []
	var sides := int(MASC["sides"])
	var m: Array = MASC["round"]
	var a := float(m[2])
	var h := float(m[3])
	var d := float(m[4])
	var c := Vec64.v(CX, ys + float(m[0]), top - float(m[1]))
	var down := Vec64.v(0.0, 0.0, -1.0)
	var rings: Array = []
	for r in MASC["round_rings"]:
		rings.append([Vec64.v(c[0], c[1], c[2] + float(r[0]) * h), a * float(r[1]), d * float(r[1]), down])
	var polys := _lathe(rings, sides, Vec64.v(c[0], c[1], c[2] + h), Vec64.v(c[0], c[1], c[2] - h))
	var sh: Array = MASC["shaft"]
	a = float(sh[0])
	d = float(sh[1])
	var p0 := Vec64.v(CX, ys + float(sh[3]), top)
	var p1 := Vec64.v(CX, ys + float(sh[4]), top - float(sh[2]))
	var run := Vec64.sub(p1, p0)
	rings = []
	for r in MASC["shaft_rings"]:
		rings.append([Vec64.add(p0, Vec64.mul(run, float(r[0]))), a * float(r[1]), d * float(r[1]), run])
	polys.append_array(_lathe(rings, sides, PackedFloat64Array(), p1))
	var out: Array = []
	for p in polys:
		out.append([p, "skin"])
	return out


## [[corners, shade], ...]: the mound, row by row from the top, six polygons across (the two in the middle are the
## line), then the six that close its bottom to a point.
static func _feminine(fr: Dictionary, tris: Array) -> Array:
	var z_a := height(fr, float(FEM["base"][0]))
	var z_b := height(fr, float(FEM["base"][1]))
	var y_a := depth(tris, CX, z_a)
	var y_b := depth(tris, CX, z_b)
	if is_nan(y_a) or is_nan(y_b):
		return []
	var base := func(z: float) -> float:                               # the skin at the middle, straight on past the fold
		return y_a + (y_b - y_a) * (z_a - z) / (z_a - z_b)
	var g := float(FEM["line"][0])
	var deep := float(FEM["line"][1])
	var reach := float(FEM["reach"])
	var sink := float(FEM["sink"])
	var rounded := float(FEM["round"])
	var rim := func(x: float, z: float) -> float:
		var y := depth(tris, CX + x, z)
		return (float(base.call(z)) if is_nan(y) else minf(y, float(base.call(z)) + reach)) + sink
	var grid: Array = []
	var rows: Array = FEM["rows"]
	for k in rows.size():
		var z := height(fr, float(rows[k][0]))
		var w := float(rows[k][1])
		var yc := float(base.call(z)) - float(rows[k][2])
		var gk := 0.0 if k == 0 else g                                  # the line starts at a point, at the top
		var dk := 0.0 if k == 0 else deep
		var left := float(rim.call(-w, z))
		var right := float(rim.call(w, z))
		grid.append([Vec64.v(CX - w, left, z), Vec64.v(CX - 0.5 * w, yc + rounded * (left - yc), z), Vec64.v(CX - gk, yc, z),
			Vec64.v(CX, yc + dk, z),
			Vec64.v(CX + gk, yc, z), Vec64.v(CX + 0.5 * w, yc + rounded * (right - yc), z), Vec64.v(CX + w, right, z)])
	var z_in := height(fr, float(FEM["inside"][0]))
	var inside := Vec64.v(CX, float(base.call(z_in)) + float(FEM["inside"][1]), z_in)
	var out: Array = []
	for i in grid.size() - 1:
		var r0: Array = grid[i]
		var r1: Array = grid[i + 1]
		for k in 6:
			var quad: Array = [r0[k], r0[k + 1], r1[k + 1], r1[k]]
			if Vec64.norm(Vec64.sub(quad[0], quad[1])) < 1e-9:           # the top row's two in the middle start at one point
				quad = quad.slice(1)
			out.append([_outward(quad, inside), "cleft" if k == 2 or k == 3 else "skin"])
	var end := Vec64.v(CX, float(base.call(height(fr, float(FEM["end"][1])))) + float(FEM["end"][2]), height(fr, float(FEM["end"][0])))
	var last: Array = grid[-1]
	for k in 6:
		out.append([_outward([last[k], last[k + 1], end], inside), "cleft" if k == 2 or k == 3 else "skin"])
	return out


## The shape at the front of this body, standing: [[corners in 3D (each x, y, z), shade ("skin": the skin's own
## color; "cleft": the line's)], ...], facing out. kind: one of GENITALS. Nothing for none, and nothing on a child.
static func shape(body: LowpolyLibrary.Body, regions: RegionMap, kind: String) -> Array:
	kind = clean_genitals(kind)
	if kind == NO_SHAPE or body == null or regions == null:
		return []
	var fr := frame(body, regions)
	if bool(fr["child"]) or (fr["tip"] as PackedFloat64Array).is_empty():
		return []
	var tris := body_triangles(body)
	return _masculine(fr, tris) if kind == MASCULINE else _feminine(fr, tris)


## How much of the skin a shape hangs from is bare (0 to 1): the share of a disc at the middle (ROOT), seen from the
## front, that lies on bare skin as the figure's first `count` polygons draw it. Anything worn over the hips takes
## that skin.
static func bare_at_root(f: LowpolyFigure, count: int, body: LowpolyLibrary.Body, regions: RegionMap) -> float:
	var fr := frame(body, regions)
	var origin := Vec64.v(CX, CY, 0.0)
	var v := view("front")
	var across: PackedFloat64Array = v[0]
	var way: PackedFloat64Array = v[1]
	var disc := _disc(0.0, height(fr, float(ROOT[0])), float(ROOT[1]))
	var got := 0.0
	for piece in _laid(disc, _seen(skin_triangles(f, count), origin, across, way), origin, across, way):
		var p: PackedFloat64Array = piece[0]
		var flat := PackedFloat64Array()
		for i in p.size() / 3:
			flat.append(Vec64.dot(Vec64.sub(Vec64.at(p, i), origin), across))
			flat.append(p[3 * i + 2])
		got += LowpolyFace._area(flat)
	return got / LowpolyFace._area(disc)


## Each mark as laid: [[its pieces on the skin [[corners in 3D, the parts each follows, the part], ...], its shade],
## ...], in the order of marks(). The figure's first `count` polygons are its body and what is worn on it.
static func laid(f: LowpolyFigure, count: int, body: LowpolyLibrary.Body, regions: RegionMap, muscle: String = NONE,
		age: String = LowpolyAge.NONE) -> Array:
	var fr := frame(body, regions)
	var origin := Vec64.v(CX, CY, 0.0)
	var tris := skin_triangles(f, count)
	var views := {}
	var out: Array = []
	for mark in marks(fr, muscle, age):
		var kind := String(mark[0])
		if not views.has(kind):
			var v := view(kind)
			views[kind] = [v[0], v[1], _seen(tris, origin, v[0], v[1])]
		var across: PackedFloat64Array = views[kind][0]
		var way: PackedFloat64Array = views[kind][1]
		var flats: Array = LowpolyAge._strip(mark[2], THICK * float(mark[3]), "both") if String(mark[1]) == "strip" else [mark[2]]
		var pieces: Array = []
		for piece in flats:
			pieces.append_array(_laid(piece, views[kind][2], origin, across, way))
		out.append([pieces, String(mark[4])])
	return out


## A character's skin marks, added to its figure as polygons of their own (piece PIECE, role ROLE, each corner
## following the parts of the skin under it), laid on the bare skin of the figure's first `count` polygons; and after
## them the shape at its front, which follows the pelvis and is there only where the skin it hangs from is bare.
## body: the figure's body; skin: the character's skin color; hair: their hair color (the patch of pubic hair);
## muscle: one of MUSCLE; age: one of LowpolyAge.AGES; genitals: one of GENITALS.
static func add(f: LowpolyFigure, count: int, body: LowpolyLibrary.Body, regions: RegionMap, muscle: String, age: String,
		skin: Color, hair: Color, genitals: String = NO_SHAPE) -> void:
	put(f, placed(f, count, body, regions, muscle, age, genitals), skin, hair, age)


## Where add() lays the marks, without their colors: [laid(), the shape at the front ([] if it is not there)]. It
## depends only on the figure's first `count` polygons, so a figure dressed once can keep it for every face drawn on
## it (LowpolyAssembler.face_on).
static func placed(f: LowpolyFigure, count: int, body: LowpolyLibrary.Body, regions: RegionMap, muscle: String,
		age: String, genitals: String = NO_SHAPE) -> Array:
	if body == null or regions == null:
		return [[], []]
	var made := shape(body, regions, genitals)
	if not made.is_empty() and bare_at_root(f, count, body, regions) < BARE:
		made = []
	return [laid(f, count, body, regions, muscle, LowpolyAge.clean(age)), made]


## The marks placed() found, added to the figure in their colors.
static func put(f: LowpolyFigure, where: Array, skin: Color, hair: Color, age: String) -> void:
	age = LowpolyAge.clean(age)
	for made in where[0]:
		var shade := String(made[1])
		var rgb := LowpolyAge.color(skin, age) if shade == "age" else hair if shade == "hair" else color(skin, shade)
		for piece in made[0]:
			var p: PackedFloat64Array = piece[0]
			var follows: Array = piece[1]
			var corners := PackedInt32Array()
			for i in p.size() / 3:
				corners.push_back(f.add_point(Vec64.v(p[3 * i], p[3 * i + 1], p[3 * i + 2]), follows[i]))
			f.polygons.append({"corners": corners, "color": rgb, "region": "", "part": String(piece[2]),
				"piece": PIECE, "hidden": false, "by": "", "at": "", "unlit": false, "role": ROLE})
	var made: Array = where[1]
	if made.is_empty():
		return
	var colors := {"skin": skin, "cleft": color(skin, "navel")}
	var known := {}                     # a corner of the shape -> its number: its polygons share it, and so its shading
	for piece in made:
		var corners := PackedInt32Array()
		for p in piece[0]:
			var at: PackedFloat64Array = p
			var key := "%.9f %.9f %.9f" % [at[0], at[1], at[2]]
			if not known.has(key):
				known[key] = f.add_point(at, {PELVIS: 1.0})
			corners.push_back(int(known[key]))
		f.polygons.append({"corners": corners, "color": colors[String(piece[1])], "region": "", "part": PELVIS,
			"piece": PIECE, "hidden": false, "by": "", "at": "", "unlit": false, "role": ROLE})
