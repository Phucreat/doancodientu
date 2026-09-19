# ui_helpers.gd
# Thư viện Static Helper tạo các thành phần UI Racing Theme chuẩn Forza Horizon
class_name UIHelpers

# ═══════════════════════════════════════════════════════
# 🎨 COLOR PALETTE — RACING DARK THEME
# ═══════════════════════════════════════════════════════
const COLOR_PRIMARY     = Color(1.0, 0.27, 0.0)      # #FF4400 Racing Orange-Red
const COLOR_SECONDARY   = Color(1.0, 0.84, 0.0)      # #FFD700 Gold
const COLOR_BG_DARK     = Color(0.04, 0.04, 0.08)     # #0A0A14 Deep Dark Blue
const COLOR_SURFACE     = Color(0.10, 0.10, 0.18)     # #1A1A2E Dark Panel
const COLOR_SURFACE_ALT = Color(0.14, 0.14, 0.22)     # Lighter panel
const COLOR_TEXT         = Color(0.94, 0.94, 0.94)     # #F0F0F0 White
const COLOR_TEXT_DIM     = Color(0.55, 0.55, 0.65)     # Dimmed text
const COLOR_ACCENT       = Color(0.0, 0.83, 1.0)      # #00D4FF Cyan Neon
const COLOR_SUCCESS      = Color(0.2, 0.85, 0.4)      # Green
const COLOR_DANGER       = Color(0.95, 0.15, 0.15)    # Red
const COLOR_SPEED_BAR    = Color(0.0, 0.83, 1.0)      # Cyan
const COLOR_ACCEL_BAR    = Color(1.0, 0.84, 0.0)      # Gold
const COLOR_HANDLE_BAR   = Color(0.2, 0.85, 0.4)      # Green
const COLOR_BRAKE_BAR    = Color(0.95, 0.15, 0.15)    # Red

# ═══════════════════════════════════════════════════════
# 🔲 STYLED PANEL — Semi-transparent dark with border
# ═══════════════════════════════════════════════════════
static func create_styled_panel(bg_color: Color = COLOR_SURFACE, border_color: Color = Color(0.3, 0.3, 0.4, 0.5), corner_radius: int = 12) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(bg_color.r, bg_color.g, bg_color.b, 0.85)
	style.corner_radius_top_left = corner_radius
	style.corner_radius_top_right = corner_radius
	style.corner_radius_bottom_left = corner_radius
	style.corner_radius_bottom_right = corner_radius
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = border_color
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	return style

# ═══════════════════════════════════════════════════════
# 🔘 STYLED BUTTON — Racing-themed with hover glow
# ═══════════════════════════════════════════════════════
static func create_styled_button(text: String, font_size: int = 22, accent_color: Color = COLOR_PRIMARY, min_width: float = 320.0) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(min_width, 56)

	# Normal state
	var normal = StyleBoxFlat.new()
	normal.bg_color = Color(accent_color.r * 0.3, accent_color.g * 0.3, accent_color.b * 0.3, 0.9)
	normal.corner_radius_top_left = 8
	normal.corner_radius_top_right = 8
	normal.corner_radius_bottom_left = 8
	normal.corner_radius_bottom_right = 8
	normal.border_width_left = 2
	normal.border_width_right = 2
	normal.border_width_top = 2
	normal.border_width_bottom = 2
	normal.border_color = accent_color
	normal.content_margin_left = 24.0
	normal.content_margin_right = 24.0
	normal.content_margin_top = 12.0
	normal.content_margin_bottom = 12.0

	# Hover state
	var hover = normal.duplicate()
	hover.bg_color = Color(accent_color.r * 0.5, accent_color.g * 0.5, accent_color.b * 0.5, 0.95)
	hover.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 1.0)

	# Pressed state
	var pressed = normal.duplicate()
	pressed.bg_color = accent_color
	pressed.border_color = Color.WHITE

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", COLOR_TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)

	return btn

# ═══════════════════════════════════════════════════════
# 📊 STAT BAR — Horizontal bar chart with label
# ═══════════════════════════════════════════════════════
static func create_stat_bar(label_text: String, value: int, max_val: int, bar_color: Color, width: float = 280.0) -> HBoxContainer:
	var hbox = HBoxContainer.new()
	hbox.custom_minimum_size = Vector2(width, 28)

	var lbl = Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(100, 0)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", COLOR_TEXT_DIM)
	hbox.add_child(lbl)

	var bar_bg = ColorRect.new()
	bar_bg.color = Color(0.15, 0.15, 0.22)
	bar_bg.custom_minimum_size = Vector2(width - 140, 14)
	bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(bar_bg)

	var bar_fill = ColorRect.new()
	bar_fill.color = bar_color
	var fill_ratio = clampf(float(value) / max(float(max_val), 1.0), 0.0, 1.0)
	bar_fill.custom_minimum_size = Vector2((width - 140) * fill_ratio, 14)
	bar_fill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# Overlay bar_fill on bar_bg position
	bar_bg.add_child(bar_fill)

	var val_lbl = Label.new()
	val_lbl.text = str(value)
	val_lbl.custom_minimum_size = Vector2(36, 0)
	val_lbl.add_theme_font_size_override("font_size", 14)
	val_lbl.add_theme_color_override("font_color", COLOR_TEXT)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hbox.add_child(val_lbl)

	return hbox

# ═══════════════════════════════════════════════════════
# 📝 STYLED LABEL — With preset sizes
# ═══════════════════════════════════════════════════════
static func create_title(text: String, font_size: int = 48, color: Color = COLOR_TEXT) -> Label:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return lbl

static func create_subtitle(text: String, font_size: int = 20, color: Color = COLOR_TEXT_DIM) -> Label:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return lbl

# ═══════════════════════════════════════════════════════
# 🔳 FULL-SCREEN BACKGROUND
# ═══════════════════════════════════════════════════════
static func create_fullscreen_bg(color: Color = COLOR_BG_DARK) -> ColorRect:
	var bg = ColorRect.new()
	bg.color = color
	bg.anchors_preset = Control.PRESET_FULL_RECT
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	return bg

# ═══════════════════════════════════════════════════════
# 🌟 SEPARATOR LINE — Glowing thin line
# ═══════════════════════════════════════════════════════
static func create_separator(color: Color = COLOR_ACCENT, height: float = 2.0) -> ColorRect:
	var sep = ColorRect.new()
	sep.color = Color(color.r, color.g, color.b, 0.6)
	sep.custom_minimum_size = Vector2(0, height)
	sep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return sep

# ═══════════════════════════════════════════════════════
# ⏱️ FORMAT TIME — MM:SS.ms
# ═══════════════════════════════════════════════════════
static func format_time(seconds: float) -> String:
	var minutes = int(seconds / 60.0)
	var secs = int(fmod(seconds, 60.0))
	var millis = int(fmod(seconds * 100.0, 100.0))
	return "%02d:%02d.%02d" % [minutes, secs, millis]

# ═══════════════════════════════════════════════════════
# 🖼️ GENERATE NOISE TEXTURE — Procedural texture generation
# ═══════════════════════════════════════════════════════
static func generate_noise_texture(width: int, height: int, base_color: Color, variation: float = 0.08) -> ImageTexture:
	var img = Image.create(width, height, false, Image.FORMAT_RGB8)
	for y in range(height):
		for x in range(width):
			var noise_val = randf_range(-variation, variation)
			var r = clampf(base_color.r + noise_val, 0.0, 1.0)
			var g = clampf(base_color.g + noise_val * 0.8, 0.0, 1.0)
			var b = clampf(base_color.b + noise_val * 0.6, 0.0, 1.0)
			img.set_pixel(x, y, Color(r, g, b))
	return ImageTexture.create_from_image(img)

# ═══════════════════════════════════════════════════════
# 💨 GENERATE RADIAL SMOKE TEXTURE — Soft circular alpha puff
# ═══════════════════════════════════════════════════════
static func generate_radial_smoke_texture(size: int = 64) -> ImageTexture:
	var img = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center = Vector2(size * 0.5, size * 0.5)
	var radius = size * 0.5
	for y in range(size):
		for x in range(size):
			var dist = center.distance_to(Vector2(x + 0.5, y + 0.5))
			var norm_dist = clampf(dist / radius, 0.0, 1.0)
			# Falloff cong êm dịu, triệt tiêu viền cạnh sắc
			var alpha = pow(1.0 - norm_dist, 2.2)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(img)

