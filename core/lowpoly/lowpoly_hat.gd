@tool
class_name LowpolyHat
extends RefCounted

## Hats made of parts, worn on the head: the game's twin of lowpoly/hat.py, checked against it corner by corner
## (tests/test_lowpoly.gd, from tests/lowpoly_expected.json). Read that file for the reasoning.
##
## A hat is a worn item made on the Items tab of the parts held items are made of (HeldItemShape), in its own space:
## its origin the middle of its band's bottom edge, its opening made RW across and RD front to back (half of each).
## Its one value of its own is its band's height on the head (GarmentItem.band), in the head's own heights (42 is the
## top of every head). On a figure it is stretched across, never up, to fit the head as dressed at its band: the
## head and what lies on it (its hair, a cap of regions, a raised hood: FITTED) is cut level at the band and a little
## above it (SLICES), and the opening becomes the oval that holds every point of those cuts GAP clear of it. What
## stands out of the head (a ponytail, a bun, horns) is not fitted, and shows through. The hat rides the head.

const RW := 7.4                    ## half the opening's width, as a hat is made
const RD := 7.0                    ## half its depth
const GAP := 0.15                  ## how far the opening stands off the head and its hair
const SLICES: Array[float] = [0.0, 0.5, 1.0]   ## the head is cut at the band and this much above it
const BAND := 38.0                 ## where a new hat's band sits on the head
const BAND_LOW := 35.0             ## no lower: above every kind of ear
const BAND_HIGH := 40.0            ## no higher: below where the crown narrows fast
## what the opening is fitted to, by piece; anything else on the head shows through
const FITTED: Array[String] = ["head", "shape:hair", "shape:hood"]
const KIND := "hat"                ## the figure's piece for it is "shape:hat"
const CX := 12.0
const EPS := 1e-9


## A hat's band height, kept within BAND_LOW to BAND_HIGH.
static func band_of(item: GarmentItem) -> float:
	return clampf(item.band, BAND_LOW, BAND_HIGH)


## Where the edges of a figure's fitted polygons cross the level z: x, y of each crossing in turn.
static func crossings(f: LowpolyFigure, z: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for poly in f.polygons:
		var p: Dictionary = poly
		if bool(p["hidden"]) or not (String(p["piece"]) in FITTED):
			continue
		var corners: PackedInt32Array = p["corners"]
		var n := corners.size()
		for i in n:
			var a := f.point64(corners[i])
			var b := f.point64(corners[(i + 1) % n])
			if (a[2] - z) * (b[2] - z) <= 0.0 and absf(a[2] - b[2]) > EPS:
				var t := (z - a[2]) / (b[2] - a[2])
				out.append(a[0] + t * (b[0] - a[0]))
				out.append(a[1] + t * (b[1] - a[1]))
	return out


## The oval a hat's opening is fitted to at world height zw: [its middle front to back, half its width, half its
## depth], or [] if nothing fitted is there. Its middle across is the figure's.
static func opening(f: LowpolyFigure, zw: float) -> Array:
	var pts := PackedFloat64Array()
	for dz in SLICES:
		pts.append_array(crossings(f, zw + dz))
	if pts.is_empty():
		return []
	var wide := 0.0
	var front := INF
	var back := -INF
	for k in pts.size() / 2:
		wide = maxf(wide, absf(pts[2 * k] - CX))
		front = minf(front, pts[2 * k + 1])
		back = maxf(back, pts[2 * k + 1])
	var hw := wide + GAP
	front -= GAP
	back += GAP
	var yc := 0.5 * (front + back)
	var hd := 0.5 * (back - front)
	var grow := 0.0                                      # every point inside, not only the widest and deepest
	for k in pts.size() / 2:
		var u := (pts[2 * k] - CX) / hw
		var v := (pts[2 * k + 1] - yc) / hd
		grow = maxf(grow, sqrt(u * u + v * v))
	if grow > 1.0:
		hw *= grow
		hd *= grow
	return [yc, hw, hd]


## How a hat with its band at `band` sits on a figure: [its middle front to back, how much it is stretched across and
## front to back, the band's height], each point of the hat (x, y, z) going to (CX + sx x, yc + sy y, zw + z); or []
## where nothing is there to fit it to. The editor's stand-in head is drawn with it.
static func fit(f: LowpolyFigure, band: float, raise: float) -> Array:
	var zw := clampf(band, BAND_LOW, BAND_HIGH) + raise
	var o := opening(f, zw)
	if o.is_empty():
		return []
	return [float(o[0]), float(o[1]) / RW, float(o[2]) / RD, zw]


## A hat's polygons on a dressed figure, as the figure has it so far: [[{pts, shares, color, part}], notes].
## colors: role -> Color. raise: how far the figure's head is raised from the head library's heights.
static func on_head(f: LowpolyFigure, item: GarmentItem, colors: Dictionary, raise: float) -> Array:
	var how := fit(f, band_of(item), raise)
	if how.is_empty():
		return [[], ["no head where its band sits"]]
	var yc: float = how[0]
	var sx: float = how[1]
	var sy: float = how[2]
	var zw: float = how[3]
	var out: Array = []
	for q in HeldItemShape.polygons(item, colors, RW / RD):     # a ring follows the opening's oval
		var flat: PackedFloat64Array = q["pts"]
		var w := PackedFloat64Array()
		var shares: Array = []
		for k in flat.size() / 3:
			w.append_array(Vec64.v(CX + sx * flat[3 * k], yc + sy * flat[3 * k + 1], zw + flat[3 * k + 2]))
			shares.append({"head": 1.0})
		out.append({"pts": w, "shares": shares, "color": q["color"], "part": "head"})
	return [out, []]
