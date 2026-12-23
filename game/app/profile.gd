extends RefCounted

# A complete generation holds both the permanent record and the suspended run.
# Never invalidate the previous generation while committing a new one.
const DEFAULTS = {"left":"A", "right":"D", "up":"W", "down":"S",
	"attack":"J","dart":"K","skill":"L","dash":"Space","potion":"Q","interact":"E"}
const STYLES = ["裂甲","牵引","回旋"]
const MAGIC = "FFX1"
var path: String
var revision := 0
var error := ""
var data := {
	"settings":{"keys":DEFAULTS.duplicate(), "music":0.65, "sfx":0.8, "low_fx":false},
	"runs":0,"wins":0,"best":0,"kills":0,"fastest":0,
	"styles":["裂甲"],"stories":[], "serial":0,"settled":0,"active":{}
}

func open(folder: String) -> void:
	path = ProjectSettings.globalize_path(folder).path_join("journey")
	var found := false
	for suffix in [".0", ".1"]:
		if not FileAccess.file_exists(path + suffix):
			continue
		found = true
		var record := read_slot(path + suffix)
		if record.get("revision",0) > revision:
			data = record
			revision = data.revision
	if found and revision == 0:
		error = "旧存档无法读取，已启用新记录"

func read_slot(file: String) -> Dictionary:
	var f := FileAccess.open(file,FileAccess.READ)
	if not f or f.get_length() < 12 or f.get_length() > 16777216: return {}
	if f.get_buffer(4).get_string_from_ascii() != MAGIC: return {}
	var length := f.get_32()
	var checksum := f.get_32()
	if length != f.get_length()-12: return {}
	var bytes := f.get_buffer(length)
	if hash(bytes) != checksum: return {}
	var d = bytes_to_var(bytes)
	if not d is Dictionary: return {}
	for field in data:
		if field == "revision": continue
		if typeof(d.get(field)) != typeof(data[field]): return {}
	if not d.settings.has_all(["keys","music","sfx","low_fx"]): return {}
	if not d.settings.keys is Dictionary or not d.settings.keys.has_all(DEFAULTS.keys()): return {}
	if not d.active.is_empty() and not d.active.has_all(["id","snapshot","room","title","style"]): return {}
	return d

func commit() -> bool:
	error = "无法写入存档，请检查磁盘空间及权限"
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK: return false
	data.revision = revision + 1
	var bytes := var_to_bytes(data)
	var file := path + "." + str(data.revision % 2)
	var f := FileAccess.open(file,FileAccess.WRITE)
	if not f: return false
	f.store_buffer(MAGIC.to_ascii_buffer())
	f.store_32(bytes.size())
	f.store_32(hash(bytes))
	f.store_buffer(bytes)
	f.flush()
	if f.get_error() != OK: return false
	f.close()
	revision = data.revision
	error = ""
	return true

func remember(title: String, lines: Array) -> void:
	if lines.is_empty(): return
	for item in data.stories:
		if item.title == title and item.lines == lines: return
	data.stories.push_front({"title":title,"lines":lines.duplicate()})

func checkpoint(sim, id: int, page: int) -> void:
	if id <= data.settled or sim.mode not in ["combat","choice"]: return
	data.active = {"id":id, "snapshot":sim.snapshot(), "room":sim.room,
		"title":sim.title, "style":sim.player.style, "page":page}
	commit()

func settle(sim, id: int) -> Array:
	var unlocked := []
	if id <= data.settled or id != data.serial or sim.mode not in ["win","loss"]: return unlocked
	data.settled = id
	data.active = {}
	data.runs += 1
	data.best = maxi(data.best,sim.room)
	data.kills += sim.stats.kills
	if sim.mode == "win":
		data.wins += 1
		if not data.fastest or sim.tick < data.fastest: data.fastest = sim.tick
	if data.best >= 5 and "牵引" not in data.styles: unlocked.append("牵引")
	if (data.best >= 8 or data.runs >= 3) and "回旋" not in data.styles: unlocked.append("回旋")
	data.styles.append_array(unlocked)
	commit()
	return unlocked
