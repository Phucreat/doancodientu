extends RefCounted

# Gameplay tuning in m/s, not a real vehicle crashworthiness model.
# Only the velocity closing along a real contact normal contributes.
static func amount(closing_speed: float, road_contact: bool, upright: bool) -> float:
	var threshold := 1.5
	var factor := 0.18
	if road_contact:
		threshold = 6.0 if upright else 3.5
		factor = 0.65 if upright else 0.8
	return clampf(pow(maxf(0.0, closing_speed - threshold), 2.0) * factor, 0.0, 100.0)
