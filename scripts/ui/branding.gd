class_name Branding
extends RefCounted
## Static accessor for the shared BrandingConfig resource. Use `Branding.logo()`
## or `Branding.app_icon()` from any menu, loading screen or splash scene.

const CONFIG_PATH := "res://resources/data/branding.tres"

static var _config: BrandingConfig = null


static func config() -> BrandingConfig:
	if _config == null:
		_config = load(CONFIG_PATH) as BrandingConfig
		if _config == null:
			_config = BrandingConfig.new()
	return _config


static func logo() -> Texture2D:
	return config().logo


static func app_icon() -> Texture2D:
	return config().app_icon


static func app_icon_small() -> Texture2D:
	return config().app_icon_small if config().app_icon_small != null else config().app_icon


static func game_title() -> String:
	return config().game_title


static func tagline() -> String:
	return config().tagline
