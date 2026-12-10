extends RefCounted

const BASE := 1.15
const DAMAGE_TO_RANGE := 1.25

static func supports_range_upgrade(definition: Dictionary) -> bool:
	return str(definition.get("cast_type", "")) not in ["", "buff", "heal", "passive"]

static func multiplier(area_bonus: float, damage_bonus: float) -> float:
	return BASE * clampf((1.0 + area_bonus) * (1.0 + maxf(0.0, damage_bonus) * DAMAGE_TO_RANGE), 1.0, 2.5)

