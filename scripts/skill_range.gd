extends RefCounted

const BASE := 1.15
const DAMAGE_TO_RANGE := 1.25
const CHARACTER_RANGE_INCREASE := 1.2

static func supports_range_upgrade(definition: Dictionary) -> bool:
	return str(definition.get("cast_type", "")) not in ["", "buff", "heal", "passive"]

static func multiplier(area_bonus: float, damage_bonus: float) -> float:
	var existing_bonus := clampf(
		(1.0 + area_bonus) * (1.0 + maxf(0.0, damage_bonus) * DAMAGE_TO_RANGE),
		1.0,
		2.5
	)
	return BASE * CHARACTER_RANGE_INCREASE * existing_bonus

static func scale_effective_distances(definition: Dictionary) -> Dictionary:
	var scaled := definition.duplicate(true)
	for key in ["dash_distance", "hunt_range"]:
		if scaled.has(key):
			scaled[key] = scale_distance(float(scaled[key]))
	var run_augment: Dictionary = scaled.get("run_augment", {})
	if run_augment.has("hunt_range"):
		run_augment["hunt_range"] = scale_distance(float(run_augment["hunt_range"]))
		scaled["run_augment"] = run_augment
	return scaled

static func scale_distance(value: float) -> float:
	return value * CHARACTER_RANGE_INCREASE

