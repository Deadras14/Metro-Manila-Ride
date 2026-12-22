class_name BrandingConfig
extends Resource
## Centralized Metro Manila Ride branding resource. Every screen reads the
## logo and app icons from a single .tres so artwork is never duplicated.

@export var game_title: String = "METRO MANILA RIDE"
@export var tagline: String = "Drive the streets of Metro Manila"
@export var logo: Texture2D
@export var logo_aspect: float = 1.5
@export var app_icon: Texture2D
@export var app_icon_small: Texture2D
@export var brand_navy: Color = Color(0.043, 0.071, 0.125, 1.0)
@export var brand_accent: Color = Color("#3B82F6")
