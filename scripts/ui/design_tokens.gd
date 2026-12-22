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
			"bg_top": Color("#081722"),
			"bg_bottom": Color("#102A38"),
			"bg_glow": Color("#155B61"),
			"surface": Color("#10232F"),
			"surface_alt": Color("#17313D"),
			"surface_raised": Color("#20404A"),
			"surface_translucent": Color(0.06, 0.14, 0.17, 0.86),
			"border": Color("#25424C"),
			"border_strong": Color("#35616A"),
			"text": Color("#F4F7FC"),
			"text_muted": Color("#A6B4CB"),
			"text_subtle": Color("#7384A1"),
			"accent": Color("#13B8A6"),
			"accent_hover": Color("#35D0BB"),
			"accent_pressed": Color("#0E9387"),
			"accent_soft": Color("#153D42"),
			"accent_text": Color("#74E2D0"),
			"on_accent": Color("#FFFFFF"),
			"success": Color("#4ED49A"),
			"warning": Color("#FFBF69"),
			"danger": Color("#FF806E"),
			"gold": Color("#FFD166"),
			"input_bg": Color("#0B1B25"),
			"scrim": Color(0.02, 0.035, 0.08, 0.78),
			"shadow": Color(0.0, 0.0, 0.0, 0.38),
			"track": Color("#25414B"),
		}
	return {
		"is_dark": false,
		"bg_top": Color("#FFFEFC"),
		"bg_bottom": Color("#F1F8F5"),
		"bg_glow": Color("#FFE5D8"),
		"surface": Color("#FFFFFF"),
		"surface_alt": Color("#F3F8F6"),
		"surface_raised": Color("#FFFFFF"),
		"surface_translucent": Color(1.0, 1.0, 1.0, 0.86),
		"border": Color("#DCE9E4"),
		"border_strong": Color("#B8D4CA"),
		"text": Color("#13252B"),
		"text_muted": Color("#586E73"),
		"text_subtle": Color("#7E9293"),
		"accent": Color("#087F73"),
		"accent_hover": Color("#0B9B8D"),
		"accent_pressed": Color("#06675F"),
		"accent_soft": Color("#E3F4EF"),
		"accent_text": Color("#08776C"),
		"on_accent": Color("#FFFFFF"),
		"success": Color("#13845B"),
		"warning": Color("#B96D20"),
		"danger": Color("#C8473D"),
		"gold": Color("#D28D27"),
		"input_bg": Color("#F8FBF9"),
		"scrim": Color(0.05, 0.08, 0.15, 0.58),
		"shadow": Color(0.08, 0.18, 0.16, 0.12),
		"track": Color("#DDEAE5"),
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
