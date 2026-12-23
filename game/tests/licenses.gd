extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path():
		printerr("Expected absolute output filename")
		quit(1)
		return
	var f := FileAccess.open(args[0],FileAccess.WRITE)
	if not f:
		quit(1)
		return
	f.store_line("Godot Engine "+Engine.get_version_info().string)
	f.store_line("https://godotengine.org/license/")
	f.store_line(Engine.get_license_text())
	for item in Engine.get_copyright_info():
		f.store_line("\n"+item.name)
		for part in item.parts:
			f.store_line("Files: "+", ".join(part.files))
			f.store_line("License: "+part.license)
			for notice in part.copyright: f.store_line(notice)
	var licenses := Engine.get_license_info()
	for key in licenses:
		f.store_line("\n"+key+"\n")
		f.store_line(licenses[key])
	f.close()
	print("LICENSES_OK")
	quit()
