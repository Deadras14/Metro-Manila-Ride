# UI Design System — Metro Manila Ride

## Visual Identity
- **Tokens:** `scripts/ui/design_tokens.gd` (`DesignTokens`)
- **Theme Builder:** `scripts/ui/ui_theme_builder.gd` (`UiThemeBuilder`) + `UIManager.theme_changed` signal
- **Palette:** Warm white and soft mint surfaces are the first-launch default, paired with high-contrast teal actions and restrained coral/amber status accents. Twilight navy remains available as the dark theme.
- **Typography:** Inter (`Regular`, `Medium`, `SemiBold`, `Bold`), MSDF font rendering enabled in `project.godot`. Sizes: Caption `12`, Small `13`, Body `15`, Subtitle `17`, Title `22`, Headline `30`, Display `44`.
- **Spacing & Radii:** 4px scale (`SPACE_1` = 4 .. `SPACE_9` = 48), radii `SM=10`, `MD=14`, `LG=20`, `XL=28`, `PILL=999`.

## Reusable Components (`scripts/ui/components/`)
- `app_button.gd` (`AppButton`): Primary, secondary, ghost, and danger buttons with icon support.
- Main menu uses dedicated `menu_primary` and `menu_secondary` button variants: compact corner radius, restrained surface fills, clear turquoise primary action, and quiet hover/focus states.
- `app_card.gd` (`AppCard`): Rounded surface container with optional border and soft shadow.
- `app_dialog.gd` (`AppDialog`): Modal confirmation/info dialog with scrim.
- `search_field.gd` (`SearchField`): Styled POI search input with clear action.
- `nav_bar.gd` (`NavBar`): Top navigation bar.
- `bottom_nav.gd` (`BottomNav`): Mobile bottom tab bar.
- `toast.gd` (`Toast`): Transient notification banner.
- `status_indicator.gd` (`AppStatusChip`): Colored dot + status text chip (named `AppStatusChip` to avoid Godot 4.8 native `StatusIndicator` collision).
- `map_marker.gd` (`MapMarker`): Category-tinted POI marker badge.
- `loading_screen.gd` (`LoadingScreen`): Progress bar + status overlay during chunk streaming.
- `vehicle_panel.gd` (`VehiclePanel`): Garage card showing vehicle specs, condition, fuel, and actions.
- `responsive_container.gd` (`ResponsiveContainer`): Viewport-adaptive layout container for mobile/desktop aspect ratios.

## Branding Resource
- `scripts/data/branding_config.gd` (`BrandingConfig`) + `resources/data/branding.tres` hold the logo, app icons, title, tagline and brand colors.
- `scripts/ui/branding.gd` (`Branding.logo()`, `Branding.app_icon()`, `Branding.app_icon_small()`) is the static accessor used by the main menu, loading screen and future splash screens.

## Screens
- `scenes/main_menu.tscn` (`scripts/ui/main_menu.gd`): Home dashboard, passenger request board with pickup/drop-off offer cards, Garage/Vehicles, Settings modal.
- Main menu layout uses a two-column dashboard on desktop and stacks its panels in portrait windows. Its hero contains a lightweight 3D low-poly Manila street vignette, lit and framed in `scripts/ui/low_poly_menu_stage.gd`, using the existing Kenney sedan and Quaternius character assets with generated city blocks, road, and palms. Passenger/driver role, district, driver profile, ride actions, Explore, Garage, and Settings remain connected to their existing systems.
- `scripts/ui/hud.gd`: In-game trip card, wallet, speed/street readout, touch controls, pause overlay.
- `scripts/ui/settings_panel.gd`: Theme toggle, quality preset, camera shake, touch controls, audio volume.
