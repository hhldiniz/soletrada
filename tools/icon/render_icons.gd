extends SceneTree
## Rasterizes the SVG icons written by generate_icons.py into the PNG files
## that need a bitmap: the boot splash and the Android launcher icons.
##
## Run from the repository root:
##     godot --headless --path . --script tools/icon/render_icons.gd

const RENDERS := [
	# [source SVG, output PNG, scale]
	["res://assets/icon/splash.svg", "res://assets/icon/splash.png", 1.5],
	["res://icon.svg", "res://assets/icon/android_main_192.png", 192.0 / 512.0],
	["res://assets/icon/android_foreground.svg", "res://assets/icon/android_foreground_432.png", 1.0],
	["res://assets/icon/android_background.svg", "res://assets/icon/android_background_432.png", 1.0],
	["res://assets/icon/android_monochrome.svg", "res://assets/icon/android_monochrome_432.png", 1.0],
]


func _init() -> void:
	var failed := false
	for render: Array in RENDERS:
		var source: String = render[0]
		var output: String = render[1]
		var scale: float = render[2]
		var image := Image.new()
		var error := image.load_svg_from_string(FileAccess.get_file_as_string(source), scale)
		if error == OK:
			error = image.save_png(output)
		if error != OK:
			printerr("Could not render %s: %s" % [source, error_string(error)])
			failed = true
			continue
		print("wrote %s (%dx%d)" % [output, image.get_width(), image.get_height()])
	quit(1 if failed else 0)
