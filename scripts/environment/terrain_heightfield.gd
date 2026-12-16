extends RefCounted
## Procedural heightfield for the Kedarnath Trek prototype terrain.
##
## Fictional game terrain inspired by the Gaurikund - Kedarnath valley:
## a climbing valley floor, a river channel, a winding trekking trail and
## steep Himalayan walls. It is NOT a geographic reconstruction.
##
## Coordinates: metres, X east, Z north, Y up. Playable area: 512 x 512 m
## centred on the origin, i.e. x/z in [-256, 256]. The height function is
## defined everywhere so the outer terrain skirt can extend the world.

const AREA_SIZE := 512.0
const HALF_AREA := 256.0
const TOTAL_CLIMB := 62.0

## Winding trekking trail (x, z), south (start) to north.
var path_points := PackedVector2Array([
	Vector2(-10, 250), Vector2(18, 180), Vector2(-22, 110), Vector2(24, 40),
	Vector2(-12, -30), Vector2(26, -100), Vector2(-6, -170), Vector2(14, -240),
])

## Mandakini-inspired river, roughly parallel to the trail in the valley floor.
var river_points := PackedVector2Array([
	Vector2(24, 250), Vector2(52, 180), Vector2(12, 110), Vector2(58, 40),
	Vector2(22, -30), Vector2(60, -100), Vector2(28, -170), Vector2(48, -240),
])

var _base_noise := FastNoiseLite.new()
var _ridge_noise := FastNoiseLite.new()
var _detail_noise := FastNoiseLite.new()
var _trail_noise := FastNoiseLite.new()
var _moisture_noise := FastNoiseLite.new()


func _init() -> void:
	_base_noise.seed = 7
	_base_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_base_noise.frequency = 0.004
	_base_noise.fractal_octaves = 4

	_ridge_noise.seed = 11
	_ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_ridge_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge_noise.frequency = 0.009
	_ridge_noise.fractal_octaves = 4

	_detail_noise.seed = 23
	_detail_noise.frequency = 0.06
	_detail_noise.fractal_octaves = 2

	_trail_noise.seed = 41
	_trail_noise.frequency = 0.09
	_trail_noise.fractal_octaves = 2

	_moisture_noise.seed = 57
	_moisture_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_moisture_noise.frequency = 0.018
	_moisture_noise.fractal_octaves = 3


## Terrain height in metres at a world position (defined outside the playable
## area too, so the world can be extended with an outer skirt).
func get_height(x: float, z: float) -> float:
	var along := clampf((HALF_AREA - z) / AREA_SIZE, 0.0, 1.0)
	var climb := along * TOTAL_CLIMB
	var p := Vector2(x, z)

	var path_dist := get_trail_distance(x, z)
	var river_dist := get_river_distance(x, z)

	# Valley floor with gentle noise.
	var base := climb + _base_noise.get_noise_2d(x, z) * 5.0

	# Mountain walls rise away from the valley floor.
	var ridge := _ridge_noise.get_noise_2d(x, z) * 0.5 + 0.5
	var valley_dist := minf(path_dist, river_dist)
	var mountain := smoothstep(26.0, 150.0, valley_dist)
	var height := base + mountain * (18.0 + ridge * 70.0) + mountain * mountain * 42.0

	# River channel carved a few metres below the valley floor.
	var river_width := 14.0 + (_detail_noise.get_noise_2d(x * 0.5, z * 0.5) * 0.5 + 0.5) * 8.0
	var river_carve := 1.0 - smoothstep(4.0, river_width, river_dist)
	var river_bed := climb - 7.0 + _detail_noise.get_noise_2d(x, z) * 0.8
	height = lerpf(height, river_bed, river_carve)

	# Trail: flatten toward a walkable, gently undulating profile.
	# Wide stone-paved pilgrimage path (~5-6 m bench).
	var path_blend := 1.0 - smoothstep(3.0, 9.5, path_dist)
	var path_height := climb + 1.0 + _base_noise.get_noise_2d(x * 1.7, z * 1.7) * 0.55
	height = lerpf(height, path_height, path_blend)

	# Gaurikund starting-village terrace (flat ground reserved for Milestone 8).
	var village_dist := p.distance_to(Vector2(-6.0, 236.0))
	var village_blend := 1.0 - smoothstep(10.0, 34.0, village_dist)
	height = lerpf(height, 3.5, village_blend)

	# Small surface detail everywhere except on the trail.
	height += _detail_noise.get_noise_2d(x, z) * 0.35 * (1.0 - path_blend)
	return height


## Distance to the trail centreline, with a noise warp so the trail width
## naturally varies (2-4 m) instead of being a perfect ribbon.
func get_trail_distance(x: float, z: float) -> float:
	var raw := _closest_on_polyline(Vector2(x, z), path_points).z
	var warp := _trail_noise.get_noise_2d(x, z) * 1.3
	return maxf(raw + warp, 0.0)


## 1 on the trail, fading to 0 at its edges (baked into chunk vertex colours).
func get_trail_weight(x: float, z: float) -> float:
	var d := get_trail_distance(x, z)
	return 1.0 - smoothstep(2.6, 5.8, d)


func get_river_distance(x: float, z: float) -> float:
	return _closest_on_polyline(Vector2(x, z), river_points).z


## Closest point on the river centreline (for bridges, water props...).
func get_closest_river_point(x: float, z: float) -> Vector2:
	var closest := _closest_on_polyline(Vector2(x, z), river_points)
	return Vector2(closest.x, closest.y)


## 0..1 moisture used for vegetation density and colour variation.
func get_moisture(x: float, z: float) -> float:
	return _moisture_noise.get_noise_2d(x, z) * 0.5 + 0.5


## Terrain normal from central differences.
func get_normal(x: float, z: float, step := 1.0) -> Vector3:
	var h_l := get_height(x - step, z)
	var h_r := get_height(x + step, z)
	var h_d := get_height(x, z - step)
	var h_u := get_height(x, z + step)
	return Vector3(h_l - h_r, 2.0 * step, h_d - h_u).normalized()


## Approximate walkable spawn position for a new game.
func get_spawn_position() -> Vector3:
	var x := -6.0
	var z := 238.0
	return Vector3(x, get_height(x, z) + 1.2, z)


## A point on the trail at parameter t (0 = start, 1 = end) plus its height.
func get_trail_point(t: float) -> Vector3:
	var total := 0.0
	for i in range(path_points.size() - 1):
		total += path_points[i].distance_to(path_points[i + 1])
	var target := clampf(t, 0.0, 1.0) * total
	var walked := 0.0
	for i in range(path_points.size() - 1):
		var a := path_points[i]
		var b := path_points[i + 1]
		var seg := a.distance_to(b)
		if walked + seg >= target:
			var p := a.lerp(b, (target - walked) / maxf(seg, 0.0001))
			return Vector3(p.x, get_height(p.x, p.y), p.y)
		walked += seg
	var end := path_points[path_points.size() - 1]
	return Vector3(end.x, get_height(end.x, end.y), end.y)


## Nearest point on a polyline. Returns (closest.x, closest.y, distance).
func _closest_on_polyline(p: Vector2, points: PackedVector2Array) -> Vector3:
	var best := Vector3(points[0].x, points[0].y, p.distance_to(points[0]))
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var closest := a + ab * t
		var d := p.distance_to(closest)
		if d < best.z:
			best = Vector3(closest.x, closest.y, d)
	return best
