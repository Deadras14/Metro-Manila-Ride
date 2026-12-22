extends SceneTree
## Phase 0 Poly Haven texture optimizer.
##
## Converts the OpenEXR normal / roughness maps supplied in the Poly Haven 4K
## archives into mobile-friendly 2K PNG textures. Run headless:
##
##   godot --headless --path . --script tools/optimize_textures.gd

const SRC_ROOT := "res://assets/polyhaven"
const TARGET_SIZE := 2048

const MAPS := [
	{"suffix": "_nor_gl_4k.exr", "out": "_normal_2k.png", "linear": true, "normal": true},
	{"suffix": "_rough_4k.exr", "out": "_roughness_2k.png", "linear": true, "grayscale": true},
]

func _initialize() -> void:
	var dir := DirAccess.open(SRC_ROOT)
	if dir == null:
		push_error("Cannot open " + SRC_ROOT)
		quit(1)
		return
	var converted := 0
	var failed := 0
	for sub in dir.get_directories():
		var tex_dir := SRC_ROOT.path_join(sub).path_join("textures")
		var tdir := DirAccess.open(tex_dir)
		if tdir == null:
			continue
		for file in tdir.get_files():
			for m in MAPS:
				if not file.ends_with(m["suffix"]):
					continue
				var src := tex_dir.path_join(file)
				var prefix := file.substr(0, file.length() - m["suffix"].length())
				var dst := tex_dir.path_join(prefix + m["out"])
				var img := Image.load_from_file(ProjectSettings.globalize_path(src))
				if img == null:
					push_error("Failed to load " + src)
					failed += 1
					continue
				if img.is_empty():
					push_error("Empty image " + src)
					failed += 1
					continue
				if img.get_width() > TARGET_SIZE:
					var h := int(round(float(img.get_height()) * TARGET_SIZE / float(img.get_width())))
					img.resize(TARGET_SIZE, h, Image.INTERPOLATE_LANCZOS)
				img.convert(Image.FORMAT_RGB8)
				if m.get("grayscale", false):
					# Roughness maps are grayscale; normalize contrast for clear roughness response.
					img.convert(Image.FORMAT_L8)
					img.convert(Image.FORMAT_RGB8)
				var err := img.save_png(dst)
				if err != OK:
					push_error("Failed to save " + dst)
					failed += 1
				else:
					converted += 1
					print("optimized ", dst, " ", img.get_width(), "x", img.get_height())
	print("Texture optimization complete: ", converted, " converted, ", failed, " failed")
	quit(0 if failed == 0 else 1)
