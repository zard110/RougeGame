extends SceneTree

const Profile = preload("res://app/profile.gd")
const Sim = preload("res://sim/run.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1:
		printerr("Expected absolute path to tools/windows_keys.py output")
		quit(1)
		return
	var last_id := 0
	var last_tick := 0
	var last_slashes := 0
	for index in 2:
		var data := Profile.new()
		data.open(args[0].path_join("after-%d"%index))
		var active: Dictionary = data.data.active
		var sim := Sim.new()
		if active.is_empty() or not sim.restore(active.snapshot):
			printerr("No valid isolated save for session ",index)
			quit(1)
			return
		print("WIN_SAVE ",index," id=",active.id," room=",sim.room," mode=",sim.mode,
			" tick=",sim.tick," stats=",JSON.stringify(sim.stats))
		if sim.room!=1 or sim.mode!="combat" or active.page!=-1 or sim.stats.slashes<=last_slashes or sim.tick<=last_tick or (index and active.id!=last_id):
			printerr("Expected continued combat and new attacks")
			quit(1)
			return
		last_tick = sim.tick
		last_id = active.id
		last_slashes = sim.stats.slashes
	print("WIN_SAVES_OK")
	quit()
