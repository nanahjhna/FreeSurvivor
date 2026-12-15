extends MeshInstance3D
## Indexed by visual style and augment tier. One shared mesh and one draw per accent.
const GLOW := preload("res://scenes/skills/skill_accent.gdshader")
const GOLD := Color("#ffad24")
const JADE := Color("#21d69d")
const IVORY := Color("#fff5cf")
static var cache := {}
var surface: SurfaceTool

static func play(host: Node3D, point: Vector3, facing: Vector3, style: String, tier: int, duration: float, finishing := true) -> void:
	var fx := new() as MeshInstance3D
	var key := "%s_%d_%s" % [style, tier, finishing]
	if not cache.has(key):
		cache[key] = fx.call("build", style, tier, finishing)
	fx.mesh = cache[key]
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = GLOW
	fx.material_override = material
	host.add_child(fx)
	fx.global_position = point
	if facing.slide(Vector3.UP).length_squared() > 0.001:
		fx.look_at(point + facing.slide(Vector3.UP), Vector3.UP)
	var tween := fx.create_tween()
	var set_phase := func(t: float): material.set_shader_parameter("phase", t)
	if style == "shield":
		var appear := minf(0.24, duration * 0.3)
		var fade := minf(0.40, duration - appear)
		tween.tween_method(set_phase, 0.0, 0.56, appear)
		tween.tween_interval(duration - appear - fade)
		tween.tween_method(set_phase, 0.56, 1.0, fade)
	else:
		tween.tween_method(set_phase, 0.0, 1.0, duration)
	tween.tween_callback(fx.queue_free)

# Tapered, faceted tube. UV.x orders the reveal from root to tip.
func tube(path: Array, widths: Array, tint: Color, start := 0.0, span := 0.6) -> void:
	var rings := []
	for i in path.size():
		var tangent: Vector3 = (path[mini(i+1,path.size()-1)] - path[maxi(i-1,0)]).normalized()
		var axis := Vector3.FORWARD if absf(tangent.y)>0.92 else Vector3.UP
		var side := tangent.cross(axis).normalized()
		var up := tangent.cross(side)
		var ring := PackedVector3Array()
		for j in 5:
			var a := TAU*j/5.0
			ring.append(path[i]+widths[i]*(side*cos(a)+up*sin(a)))
		rings.append(ring)
	for i in range(path.size()-1):
		for j in 5:
			for corner in [0,1,2,2,1,3]:
				var row: int = i + (int(corner) >> 1)
				var col: int = (j + (corner & 1)) % 5
				surface.set_color(tint.lerp(IVORY,0.7) if j == 1 else tint.darkened(0.26) if j == 4 else tint)
				surface.set_uv(Vector2(start + span*row/float(path.size()-1),0))
				surface.add_vertex(rings[row][col])

func sword(base: Vector3, axis: Vector3, size: float) -> void:
	var side := Vector3.RIGHT * size
	tube([base,base+axis*size*0.22,base+axis*size*0.72,base+axis*size],[0.04,0.17*size,0.105*size,0.004],GOLD,0.20,0.45)
	var guard := base + axis*size*0.20
	tube([guard-side*0.24+axis*0.12,guard,guard+side*0.24+axis*0.12],[0.009,0.095*size,0.009],IVORY,0.22,0.22)

func vortex(style: String, tier: int, finishing: bool) -> void:
	var turns := 1.08 if style=="hurricane" else 0.52
	for j in range(2+tier):
		var points := []
		var widths := []
		for i in 33:
			var t := i/32.0
			var a := TAU*(turns*t+0.11*j)
			var r := 0.72+t*1.38
			points.append(Vector3(cos(a)*r,0.15+j*0.24+sin(t*PI)*0.72,sin(a)*r))
			widths.append(0.008+sin(t*PI)*(0.13 if j%2==0 else 0.065))
		tube(points,widths,JADE,0.035*j,0.53)
	if tier == 2 and finishing and style in ["hurricane", "knee_punch"]:
		var spine := []
		var girth := []
		for i in 33:
			var t := i/32.0
			var a := 4.9*t
			spine.append(Vector3(sin(a)*1.8,0.15+2.15*t,cos(a)*1.8))
			girth.append(0.02+0.22*t)
		tube(spine,girth,JADE,0.12,0.46)
		var head: Vector3 = spine[-1]
		var nose := head + Vector3(0.35,0.07,0.66)
		tube([head,head+Vector3.UP*0.12,nose],[0.25,0.32,0.13],JADE,0.49,0.14)
		tube([head-Vector3.UP*0.08,nose-Vector3.UP*0.24],[0.15,0.05],JADE,0.49,0.14)
		for sign_x in [-1.0,1.0]:
			var horn := Vector3(float(sign_x)*0.16,0.15,0)
			tube([head+horn,head+horn*2.2+Vector3.BACK*-0.2,head+horn*3.2+Vector3.UP*0.25],[0.1,0.055,0.004],IVORY,0.48,0.16)

# A broad curved blade with a bright cutting edge. UV.y selects its release motion.
func augment_blade(path: Array, breadth: Vector3, tint: Color, delay: float, motion: float) -> void:
	for i in range(path.size() - 1):
		for band in 2:
			for corner in [0, 1, 2, 2, 1, 3]:
				var row: int = i + (int(corner) >> 1)
				var edge: int = band + (int(corner) & 1)
				var t := row / float(path.size() - 1)
				var width := pow(sin(PI * t), 0.7) if row > 0 and row < path.size() - 1 else 0.0
				var offset := [0.0, 0.78, 1.0]
				surface.set_color([tint.darkened(0.42), tint, IVORY][edge])
				surface.set_uv(Vector2(delay + t * 0.32, motion))
				surface.add_vertex(path[row] + breadth * width * float(offset[edge]))

func add_damage_release(style: String, tier: int) -> void:
	var count := 3 if tier == 1 else 4
	for j in count:
		var path := []
		var offset := j / float(count - 1) - 0.5
		var breadth := Vector3.UP
		var tint := Color("#ff7018")
		var motion := 1.0
		for i in 17:
			var t := i / 16.0
			var p: Vector3
			match style:
				"ground":
					# The front lifts after the initial cut, exposing a fan of hot facets.
					p = Vector3(offset * (1.4 + 5.0 * t), 0.12 + t*t*(2.9-absf(offset)), -0.45 - t*1.65)
					breadth = Vector3(0.42 + offset, 1.18, 0.2)
				"sword_combo":
					var angle := t * 2.0 - 1.0
					var slope := 1.0 if j % 2 == 0 else -1.0
					p = Vector3(angle*1.65, 0.35 + slope*angle*0.88, -0.75 - sin(PI*t)*0.30)
					breadth = Vector3.UP * 0.30
				"sword_sweep", "crescent":
					var angle := lerpf(-1.38, 1.38, t)
					var radius := 1.25 + j*0.35
					p = Vector3(sin(angle)*radius, 0.1+sin(PI*t)*0.25, -cos(angle)*radius)
					breadth = Vector3.UP * (0.42+j*0.14)
					if style == "crescent":
						tint = JADE
						motion = 2.0
				"hurricane", "knee_punch":
					var a := j * TAU / count + t * 1.8
					var radius := 1.5 + t * 1.15
					p = Vector3(cos(a)*radius, 0.2 + t*1.35, sin(a)*radius)
					breadth = Vector3.UP * 1.05
					tint = Color("#00a7c4")
					motion = 2.0
				_:
					# Lances open from the hit point into a forward pressure cone.
					var a := j * TAU / count
					var side := Vector3(cos(a), sin(a), 0)
					p = side * (0.22 + 1.25*t) + Vector3.FORWARD * (2.25*t)
					breadth = side * 0.85
					if style in ["flying_kick", "punch_combo", "punch_elbow"]:
						tint = Color("#00a7c4")
			path.append(p)
		augment_blade(path, breadth, tint, 0.12 + j*0.035, motion)

func build(style: String, tier: int, finishing := true) -> ArrayMesh:
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match style:
		"hurricane","crescent","knee_punch":
			vortex(style,tier,finishing)
		"shield":
			for j in range(1+tier*2):
				var a := j*TAU/(1+tier*2)
				var mid := Vector3(sin(a),0.95,cos(a))*1.1
				var side := Vector3(cos(a),0,-sin(a))*0.44
				tube([mid-Vector3.UP*0.65,mid-side,mid-side+Vector3.UP*0.44,mid+Vector3.UP*0.62,mid+side+Vector3.UP*0.44,mid+side,mid-Vector3.UP*0.65],[0.055,0.06,0.06,0.085,0.06,0.06,0.055],Color.CORAL)
				tube([mid-Vector3.UP*0.34,mid+Vector3.UP*0.38],[0.035,0.055],IVORY)
		"ground","sword_sweep","sword_combo":
			for j in range(3+tier):
				var points := []
				var widths := []
				for i in 25:
					var t := i/24.0
					var a := lerpf(-1.4,1.4,t)
					var height := (0.15+sin(t*PI)*1.9) if style=="ground" else (0.15+t*(1.6 if j%2==0 else -1.3)) if style=="sword_combo" else 0.12
					points.append(Vector3(sin(a)*(1.7+0.19*j),height+j*0.11,-cos(a)*(1.3+0.18*j)))
					widths.append(0.008+sin(PI*t)*(0.12+0.025*j))
				tube(points,widths,GOLD,0.04*j,0.48)
			if tier>0:
				for j in range(3+tier):
					var x := j/float(2+tier)*2.0-1.0
					var origin := Vector3(x*1.4,0,-0.75)
					var axis := Vector3(x*0.5,1,-0.18).normalized()
					if tier==2 and style=="ground":
						sword(origin,axis,2.7-absf(x)*0.65)
					else:
						tube([origin,origin+axis*0.45,origin+axis*(1.35+0.35*cos(j))],[0.035,0.17,0.006],GOLD,0.24,0.38)
		_:
			var martial := style in ["flying_kick","punch_combo","punch_elbow"]
			var tint := JADE if martial else GOLD
			var size_scale := 1.45 if style == "flying_kick" else 1.0
			for j in range(2+tier):
				var p := []
				var w := []
				for i in 25:
					var a := TAU*i/24.0
					var r := (0.40+j*0.15) * size_scale
					p.append(Vector3(cos(a)*r,sin(a)*r,-j*0.34 * size_scale))
					w.append((0.055+0.018*sin(a*3.0)) * size_scale)
				tube(p,w,tint,0.06*j,0.32)
			if tier==2 and style=="sword_cut":
				sword(Vector3.ZERO,Vector3.FORWARD,2.8)
			if tier==2 and style=="flying_kick":
				for wing in [-1.0,1.0]:
					for feather in 5:
						tube([Vector3.ZERO,Vector3(wing*1.05,0.55,0.1),Vector3(wing*(2.7-feather*0.22),0.95-feather*0.2,1.0+feather*0.16)],[0.16,0.24,0.008],JADE,0.16,0.4)
			if tier > 0 and style != "sword_cut" and finishing:
				for j in range(4+tier*2):
					var a := TAU*j/(4+tier*2)
					var d := Vector3(cos(a),sin(a),-0.6)
					tube([d*0.24*size_scale,d*0.61*size_scale,d*(1.0+tier*0.19)*size_scale],[0.03*size_scale,0.12*size_scale,0.004*size_scale],tint,0.22,0.36)
	if style == "punch_combo" and finishing and tier > 0:
		for j in 3:
			var loop := []
			var widths := []
			for i in 25:
				var a := TAU*i/24.0
				var r := 0.52+j*0.30
				loop.append(Vector3(cos(a)*r, sin(a)*r, -0.22*j))
				widths.append(0.052)
			tube(loop, widths, IVORY, 0.12*j, 0.24)
	if tier > 0 and style != "shield":
		add_damage_release(style, tier)
	return surface.commit()

