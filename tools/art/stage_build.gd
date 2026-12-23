extends SceneTree

# From repository root run Godot --headless --path game --script ../tools/art/stage_build.gd
# Optionally append -- road sky6 etc. Only listed originals will be converted.
func _init() -> void:
	var requests := OS.get_cmdline_user_args()
	var failures := 0
	for name in ["road","mill","sky"]:
		for i in range(1,7):
			var stub:String = name+("" if i==1 else str(i))
			if not requests.is_empty() and stub not in requests:
				continue
			var source := ProjectSettings.globalize_path("res://../work/atelier/raw/"+stub+".png").simplify_path()
			var dest := "res://art/stage/"+stub+".webp"
			if not FileAccess.file_exists(source):
				printerr("missing ",source)
				failures+=1
				continue
			if FileAccess.file_exists(dest) and FileAccess.get_modified_time(dest)>FileAccess.get_modified_time(source):
				continue
			var art := Image.new()
			var data := FileAccess.get_file_as_bytes(source)
			var err := art.load_jpg_from_buffer(data) if data[0]==255 else art.load_png_from_buffer(data)
			if err!=OK or art.is_empty():
				printerr("cannot read ",source)
				failures+=1
				continue
			var ratio := float(art.get_width())/art.get_height()
			if absf(ratio-16.0/9.0)>.08:
				printerr("unexpected aspect ",art.get_size()," ",source)
				failures+=1
				continue
			print(stub," ",art.get_size()," -> 1920x1080")
			art.convert(Image.FORMAT_RGB8)
			art.resize(1920,1080,Image.INTERPOLATE_LANCZOS)
			if art.save_webp(dest,true,.90)!=OK:
				failures+=1
	quit(failures)
