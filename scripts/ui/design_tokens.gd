class_name DesignTokens
extends RefCounted
## Single source of truth for the Metro Manila Ride visual language.
## Deep navy / charcoal base, white surfaces, blue accent, Inter typography,
## 4px spacing scale and rounded geometry shared by every screen.

const FONTS := {
	"regular": "res://assets/fonts/inter/Inter-Regular.ttf",
	"medium": "res://assets/fonts/inter/Inter-Medium.ttf",
	"semibold": "res://assets/fonts/inter/Inter-SemiBold.ttf",
	"bold": "res://assets/fonts/inter/Inter-Bold.ttf",
}

const SPACE_1 := 4
const SPACE_2 := 8
const SPACE_3 := 12
const SPACE_4 := 16
const SPACE_5 := 20
const SPACE_6 := 24
const SPACE_7 := 32
const SPACE_8 := 40
const SPACE_9 := 48

const RADIUS_SM := 10
const RADIUS_MD := 14
const RADIUS_LG := 20
const RADIUS_XL := 28
const RADIUS_PILL := 999

const FONT_CAPTION := 12
const FONT_SMALL := 13
const FONT_BODY := 15
const FONT_SUBTITLE := 17
const FONT_TITLE := 22
const FONT_HEADLINE := 30
const FONT_DISPLAY := 44

const ICON_DIR := "res://assets/icons/"
const ICON_PATHS := {
	"play": "play", "settings": "settings", "car": "car", "pin": "pin",
	"search": "search", "close": "close", "check": "check", "wallet": "wallet",
	"star": "star", "route": "route", "user": "user", "pause": "pause",
	"fuel": "fuel", "wrench": "wrench", "moon": "moon", "sun": "sun",
	"back": "arrow_left", "home": "home", "box": "box", "chevron": "chevron_right",
	"location": "location", "clock": "clock", "shield": "shield",
	"horn": "horn", "headlight": "headlight", "camera": "camera",
	"handbrake": "handbrake", "steer_left": "steer_left", "steer_right": "steer_right",
	"indicator_left": "indicator_left", "indicator_right": "indicator_right",
	"accelerator": "accelerator", "brake": "brake", "door": "door",
}

static var _fonts: Dictionary = {}
static var _icon_cache: Dictionary = {}


static func font(weight: String = "regular") -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var path: String = FONTS.get(weight, FONTS["regular"])
	var f := load(path) as Font
	if f == null:
		f = load(FONTS["regular"]) as Font
	_fonts[weight] = f
	return f


static func icon(icon_name: String) -> Texture2D:
	if _icon_cache.has(icon_name):
		return _icon_cache[icon_name]
	var file: String = ICON_PATHS.get(icon_name, icon_name)
	var tex := load(ICON_DIR + file + ".svg") as Texture2D
	_icon_cache[icon_name] = tex
	return tex


static func palette(dark: bool) -> Dictionary:
	if dark:
		return {
			"is_dark": true,
			"bg_top": Color("#0A1020"),
			"bg_bottom": Color("#121E36"),
			"bg_glow": Color("#1B3A78"),
			"surface": Color("#111B2E"),
			"surface_alt": Color("#18243B"),
			"surface_raised": Color("#1D2B46"),
			"surface_translucent": Color(0.07, 0.11, 0.18, 0.82),
			"border": Color("#223252"),
			"border_strong": Color("#31456E"),
			"text": Color("#F4F7FC"),
			"text_muted": Color("#A6B4CB"),
			"text_subtle": Color("#7384A1"),
			"accent": Color("#3B82F6"),
			"accent_hover": Color("#5B9BFF"),
			"accent_pressed": Color("#2563EB"),
			"accent_soft": Color("#1A3159"),
			"accent_text": Color("#8CB8FF"),
			"on_accent": Color("#FFFFFF"),
			"success": Color("#34D399"),
			"warning": Color("#FBBF24"),
			"danger": Color("#F87171"),
			"gold": Color("#F6C453"),
			"input_bg": Color("#0D1626"),
			"scrim": Color(0.02, 0.035, 0.08, 0.78),
			"shadow": Color(0.0, 0.0, 0.0, 0.38),
			"track": Color("#22314F"),
		}
	return {
		"is_dark": false,
		"bg_top": Color("#F8FAFD"),
		"bg_bottom": Color("#E7EEF9"),
		"bg_glow": Color("#D6E4FB"),
		"surface": Color("#FFFFFF"),
		"surface_alt": Color("#F1F5FB"),
		"surface_raised": Color("#FFFFFF"),
		"surface_translucent": Color(1.0, 1.0, 1.0, 0.86),
		"border": Color("#DCE4F1"),
		"border_strong": Color("#C3D1E6"),
		"text": Color("#0E1729"),
		"text_muted": Color("#52647E"),
		"text_subtle": Color("#7F8FA8"),
		"accent": Color("#2563EB"),
		"accent_hover": Color("#3B82F6"),
		"accent_pressed": Color("#1D4ED8"),
		"accent_soft": Color("#E3EDFF"),
		"accent_text": Color("#1E4FBF"),
		"on_accent": Color("#FFFFFF"),
		"success": Color("#059669"),
		"warning": Color("#D97706"),
		"danger": Color("#DC2626"),
		"gold": Color("#B7791F"),
		"input_bg": Color("#F4F7FC"),
		"scrim": Color(0.05, 0.08, 0.15, 0.58),
		"shadow": Color(0.08, 0.14, 0.26, 0.16),
		"track": Color("#D7E2F2"),
	}


static func category_color(category: String, dark: bool) -> Color:
	var p := palette(dark)
	match category:
		"food": return Color("#F59E0B")
		"shopping": return Color("#8B5CF6")
		"health": return Color("#EF4444")
		"transport": return p.accent
		"education": return Color("#0EA5E9")
		"finance": return Color("#10B981")
		"worship": return Color("#A78BFA")
		"leisure": return Color("#22C55E")
		"culture": return Color("#F472B6")
		"lodging": return Color("#FB923C")
		"services": return Color("#64748B")
		"business": return Color("#6366F1")
		"place": return Color("#94A3B8")
		"landmark": return p.gold
	return p.accent


static func category_label(category: String) -> String:
	return category.capitalize()
