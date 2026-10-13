class_name DriveEvaluation
extends RefCounted

static func evaluate(results: Dictionary, challenge: Dictionary = {}) -> Dictionary:
	var feedback: Array[String] = []
	var passed := bool(results.get("mission_completed", true))
	if not challenge.has("distance_m"):
		passed = passed and int(results.get("laps_completed", 0)) >= int(results.get("target_laps", 1))
	if not passed:
		feedback.append("Chưa hoàn thành tuyến và điểm dừng của nhiệm vụ.")
	if bool(challenge.get("manual_required", false)) and not bool(results.get("manual_launch", false)):
		passed = false
		feedback.append("Hãy dùng số tay: đạp côn, gài số 1 rồi khởi hành.")
	if int(results.get("resets", 0)) > 0:
		passed = false
		feedback.append("Hãy hoàn thành lại tuyến mà không reset xe.")
	if float(results.get("health", 100.0)) < float(challenge.get("min_health", 75.0)):
		passed = false
		feedback.append("Xe hư hại quá mức cho phép; hãy giảm tốc trước tình huống khó.")
	var clean := int(results.get("violations", 0)) == 0 and float(results.get("health", 100.0)) >= 95.0
	var comfortable := int(results.get("harsh_brakes", 0)) <= int(challenge.get("max_harsh_brakes", 1))
	if not clean:
		feedback.append("Giữ đúng tốc độ và tăng khoảng cách với xe phía trước.")
	if not comfortable:
		feedback.append("Có %d lần phanh gấp. Quan sát xa và bắt đầu giảm tốc sớm hơn." % int(results.harsh_brakes))
	var sporting := str(challenge.get("rules", "road")) == "closed" or (challenge.is_empty() and int(results.get("mode", 0)) == 0)
	var bonus := comfortable and float(results.get("overspeed_seconds", 0.0)) < 2.0
	if sporting:
		bonus = float(results.get("total_time", 0.0)) > 0.0 and float(results.total_time) <= float(challenge.get("target_time", 300.0))
	if feedback.is_empty():
		feedback.append("Chuyến đi ổn định. Hãy giữ nhịp ga và cách quan sát này ở tuyến tiếp theo.")
	var stars := (1 + int(clean) + int(bonus)) if passed else 0
	return {"passed": passed, "stars": stars, "feedback": feedback,
		"xp": 80 + stars * 55 if passed else 20, "credits": 300 + stars * 250 if passed else 0}
