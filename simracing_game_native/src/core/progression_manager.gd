# progression_manager.gd
# Hồ sơ người chơi cục bộ: điểm kỹ năng, phần thưởng và tiến trình Career.
extends Node

const SAVE_PATH := "user://simracing_profile_v1.save"
const PROFILE_VERSION := 1

const SafeSave = preload("res://src/core/safe_save.gd")
var save_path := SAVE_PATH
var save_error := ""
var recovered_backup := false
var profile: Dictionary = {}

func _ready() -> void:
	load_profile()

func _default_profile() -> Dictionary:
	return {
		"version": PROFILE_VERSION,
		"driver_xp": 0,
		"credits": 0,
		"career_stars": 0,
		"completed_challenges": {},
		"best_laps": {},
		"achievements": {},
		"total_distance_km": 0.0,
		"clean_races": 0
	}

func load_profile() -> void:
	var result := SafeSave.load_data(save_path, _default_profile(), _valid_profile)
	profile = result.data
	save_error = result.error
	recovered_backup = result.recovered

func save_profile() -> void:
	var error := SafeSave.write_data(save_path, profile, _valid_profile)
	save_error = "Không lưu được hồ sơ (%s)." % error_string(error) if error != OK else ""
	if not save_error.is_empty():
		push_warning(save_error)

func _valid_profile(data: Dictionary) -> bool:
	if data.get("version") != PROFILE_VERSION:
		return false
	for key in ["driver_xp", "credits", "career_stars", "clean_races", "total_distance_km"]:
		if not SafeSave.number(data.get(key), 0.0, 1e12):
			return false
	for key in ["completed_challenges", "best_laps", "achievements"]:
		if not data.get(key) is Dictionary:
			return false
	for value in data.completed_challenges.values():
		if not value is Dictionary or not SafeSave.number(value.get("stars"), 0, 3) or not SafeSave.number(value.get("best_time"), 0, 1e9):
			return false
	for value in data.best_laps.values():
		if not SafeSave.number(value, 0, 1e9):
			return false
	for value in data.achievements.values():
		if not value is bool:
			return false
	return true

func get_level() -> int:
	return 1 + int(profile.get("driver_xp", 0)) / 500

func get_credits() -> int:
	return int(profile.get("credits", 0))

func get_stars() -> int:
	return int(profile.get("career_stars", 0))

func is_challenge_completed(challenge_id: String) -> bool:
	return profile.get("completed_challenges", {}).has(challenge_id)

func record_race(results: Dictionary, challenge: Dictionary = {}) -> Dictionary:
	var health := float(results.get("health", 100.0))
	var violations := int(results.get("violations", 0))
	var top_speed := float(results.get("top_speed", 0.0))
	var total_time := float(results.get("total_time", 0.0))
	var best_lap := float(results.get("best_lap", 0.0))
	var evaluation := DriveEvaluation.evaluate(results, challenge)
	var stars := int(evaluation.stars)
	var xp := int(evaluation.xp)
	var credits := int(evaluation.credits)
	profile.driver_xp = int(profile.get("driver_xp", 0)) + xp
	profile.credits = int(profile.get("credits", 0)) + credits
	profile.total_distance_km = float(profile.get("total_distance_km", 0.0)) + float(results.get("distance_km", 0.0))
	if bool(evaluation.passed) and violations == 0 and health >= 95.0:
		profile.clean_races = int(profile.get("clean_races", 0)) + 1

	var challenge_id := str(challenge.get("id", ""))
	var first_completion := false
	if not challenge_id.is_empty() and bool(evaluation.passed):
		var completed: Dictionary = profile.get("completed_challenges", {})
		first_completion = not completed.has(challenge_id)
		var previous_stars := int(completed.get(challenge_id, {}).get("stars", 0))
		var previous_time := float(completed.get(challenge_id, {}).get("best_time", 0.0))
		var best_time := total_time if previous_time <= 0.0 else minf(previous_time, total_time)
		completed[challenge_id] = {"stars": max(previous_stars, stars), "best_time": best_time}
		profile.completed_challenges = completed
		profile.career_stars = int(profile.get("career_stars", 0)) + max(0, stars - previous_stars)

	var lap_key := str(results.get("track_id", "")) + "_" + str(results.get("car_id", ""))
	if bool(evaluation.passed) and best_lap > 0.0 and best_lap < 9999.0:
		var best_laps: Dictionary = profile.get("best_laps", {})
		if not best_laps.has(lap_key) or best_lap < float(best_laps[lap_key]):
			best_laps[lap_key] = best_lap
			profile.best_laps = best_laps
	profile.achievements = _derive_achievements()
	save_profile()
	evaluation.merge({"level": get_level(), "new_challenge": first_completion})
	return evaluation

func _derive_achievements() -> Dictionary:
	return {
		"first_finish": int(profile.get("driver_xp", 0)) > 0,
		"clean_driver": int(profile.get("clean_races", 0)) >= 3,
		"road_master": int(profile.get("career_stars", 0)) >= 12
	}
