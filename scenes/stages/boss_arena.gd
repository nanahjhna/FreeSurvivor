extends Node3D

## Lightweight visual for the temporary boss arena boundary.
## Collision and movement clamping stay in stage_grassland.gd so the field
## cannot interfere with the existing physics layers.
const RING_SEGMENTS := 96
const RING_HEIGHTS := [0.08, 1.25, 2.45, 3.65]

var radius := 13.44
var _rings: Array[MeshInstance3D] = []
var _pulse_time := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func configure(field_radius: float) -> void:
	radius = maxf(1.0, field_radius)
	_rebuild_visual()


func _process(delta: float) -> void:
	if _rings.is_empty():
		return
	_pulse_time += delta
	var pulse := 1.0 + sin(_pulse_time * 3.0) * 0.018
	for ring in _rings:
		if is_instance_valid(ring):
			ring.scale = Vector3(pulse, 1.0, pulse)


func _rebuild_visual() -> void:
	for ring in _rings:
		if is_instance_valid(ring):
			ring.queue_free()
	_rings.clear()
	for index in range(RING_HEIGHTS.size()):
		var height := float(RING_HEIGHTS[index])
		var alpha := 0.78 if index == 0 else 0.18
		_add_ring(height, alpha)


func _add_ring(height: float, alpha: float) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.18, 0.78, 1.0, alpha)
	material.emission_enabled = true
	material.emission = Color(0.08, 0.55, 1.0)
	material.emission_energy_multiplier = 2.2

	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, material)
	for index in range(RING_SEGMENTS + 1):
		var angle := TAU * float(index) / float(RING_SEGMENTS)
		mesh.surface_add_vertex(Vector3(cos(angle) * radius, height, sin(angle) * radius))
	mesh.surface_end()

	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	_rings.append(ring)
