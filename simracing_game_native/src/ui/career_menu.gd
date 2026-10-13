# career_menu.gd
class_name CareerMenu
extends Control

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	add_child(UIHelpers.create_fullscreen_bg(Color(0.035, 0.045, 0.08)))
	var gm = get_node_or_null("/root/GameManager")
	var progression = get_node_or_null("/root/ProgressionManager")
	var title = UIHelpers.create_title("🎓  ROAD MASTERY CAREER", 38, UIHelpers.COLOR_SECONDARY)
	title.position = Vector2(70, 45)
	add_child(title)
	var profile = Label.new()
	profile.position = Vector2(74, 100)
	profile.add_theme_font_size_override("font_size", 18)
	profile.add_theme_color_override("font_color", UIHelpers.COLOR_ACCENT)
	if progression:
		profile.text = "Tay lái cấp %d   •   %d XP   •   %d CR   •   %d ★ Career" % [progression.get_level(), progression.profile.get("driver_xp", 0), progression.get_credits(), progression.get_stars()]
	add_child(profile)
	var achievement_label := Label.new()
	achievement_label.position = Vector2(74, 126)
	achievement_label.add_theme_font_size_override("font_size", 14)
	achievement_label.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT_DIM)
	if progression:
		var unlocked: Array[String] = []
		var achievements: Dictionary = progression.profile.get("achievements", {})
		if bool(achievements.get("first_finish", false)): unlocked.append("Về đích đầu tiên")
		if bool(achievements.get("clean_driver", false)): unlocked.append("Tay lái sạch")
		if bool(achievements.get("road_master", false)): unlocked.append("Road Master")
		achievement_label.text = "Danh hiệu: " + (", ".join(unlocked) if not unlocked.is_empty() else "Chưa mở khóa")
	add_child(achievement_label)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(70, 160)
	scroll.size = Vector2(1460, 620)
	add_child(scroll)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(1400, 600)
	list.add_theme_constant_override("separation", 14)
	scroll.add_child(list)
	if gm:
		for challenge in gm.career_challenges:
			list.add_child(_make_challenge_card(challenge, progression, gm))
	var back := UIHelpers.create_styled_button("⬅  VỀ MENU CHÍNH", 18, UIHelpers.COLOR_SURFACE_ALT, 270)
	back.position = Vector2(70, 815)
	back.pressed.connect(func():
		if gm: gm.go_to_main_menu())
	add_child(back)

func _make_challenge_card(challenge: Dictionary, progression: Node, gm: Node) -> PanelContainer:
	var complete: bool = progression != null and progression.is_challenge_completed(str(challenge.id))
	var completion: Dictionary = progression.profile.get("completed_challenges", {}).get(str(challenge.id), {}) if progression else {}
	var earned_stars := int(completion.get("stars", 0))
	var required := int(challenge.get("requires_stars", 0))
	var unlocked: bool = progression == null or progression.get_stars() >= required
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1380, 116)
	card.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(UIHelpers.COLOR_SURFACE, UIHelpers.COLOR_SUCCESS if complete else UIHelpers.COLOR_PRIMARY, 14))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	card.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var name_label := Label.new()
	name_label.text = ("✅  " if complete else ("🏁  " if unlocked else "🔒  ")) + str(challenge.name) + (("   " + "★".repeat(earned_stars) + "☆".repeat(3 - earned_stars)) if complete else "")
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_color", UIHelpers.COLOR_SECONDARY)
	info.add_child(name_label)
	var desc := Label.new()
	desc.text = str(challenge.description) + "  |  Mục tiêu: " + str(challenge.objective) + ("" if unlocked else "  |  Cần %d★ Career" % required)
	desc.add_theme_font_size_override("font_size", 15)
	desc.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT_DIM)
	info.add_child(desc)
	var play := UIHelpers.create_styled_button("CHẠY LẠI" if complete else "BẮT ĐẦU", 17, UIHelpers.COLOR_PRIMARY, 170)
	play.disabled = not unlocked
	play.pressed.connect(func(): gm.start_career_challenge(str(challenge.id)))
	row.add_child(play)
	return card
