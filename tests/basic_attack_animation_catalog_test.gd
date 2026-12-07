extends SceneTree

const SOURCE_PATH := "res://assets/rig/exported-model.glb"
const REQUIRED_CLIPS := [
	"Standing_Melee_Combo_Attack_Ver__1",
	"Standing_Melee_Combo_Attack_Ver__2",
	"Standing_Melee_Combo_Attack_Ver__3",
]

func _initialize() -> void:
	var loader := preload("res://scripts/character_animation_source.gd")
	var library := loader.get_source_library(SOURCE_PATH)
	if library == null:
		printerr("BASIC ATTACK ANIMATION TEST FAILED: source library missing")
		quit(1)
		return
	var missing: Array[String] = []
	for clip in REQUIRED_CLIPS:
		if not library.has_animation(clip):
			missing.append(clip)
	if not missing.is_empty():
		printerr("BASIC ATTACK ANIMATION TEST FAILED: missing ", missing)
		quit(1)
		return
	print("BASIC ATTACK ANIMATION TEST OK: ", REQUIRED_CLIPS)
	quit(0)
