extends RefCounted

# A complete generation holds both the permanent record and the suspended run.
# Never invalidate the previous generation while committing a new one.
const DEFAULTS = {"left":"A", "right":"D", "up":"W", "down":"S",
	"attack":"J","dart":"K","skill":"L","dash":"Space","potion":"Q","interact":"E"}
const STYLES = ["裂甲","牵引","回旋"]
const MAGIC = "FFX1"
const MAX_SLOT_BYTES = 16777216
var path: String
var revision := 0
var error := ""
var browser
var persistent := true
var data := {
	"settings":{"keys":DEFAULTS.duplicate(), "music":0.65, "sfx":0.8, "low_fx":false},
	"runs":0,"wins":0,"best":0,"kills":0,"fastest":0,
	"styles":["裂甲"],"stories":[], "serial":0,"settled":0,"active":{},"lessons":0,"intro_step":-1
}

func open(folder: String) -> void:
	path = ProjectSettings.globalize_path(folder).path_join("journey")
	var found := false
	for slot in 2:
		var record: Dictionary
		if browser:
			var encoded = browser.readSlot(slot)
			if encoded == null:
				persistent = false
				continue
			if encoded.is_empty(): continue
			# Marshalls logs an engine error for malformed Base64. Treat it
			# just like a truncated slot so the older record can still load.
			if encoded.length() % 4 == 0 and encoded.length() <= MAX_SLOT_BYTES * 4 / 3 + 4 \
					and RegEx.create_from_string(r"^[A-Za-z0-9+/]+={0,2}\z").search(encoded):
				record = decode_slot(Marshalls.base64_to_raw(encoded))
		else:
			var file := path + "." + str(slot)
			if not FileAccess.file_exists(file): continue
			record = read_slot(file)
		found = true
		if record.get("revision",0) > revision:
			data = record
			revision = data.revision
	if found and revision == 0:
		error = "旧存档无法读取，已启用新记录"

func read_slot(file: String) -> Dictionary:
	var f := FileAccess.open(file,FileAccess.READ)
	if not f or f.get_length() > MAX_SLOT_BYTES: return {}
	return decode_slot(f.get_buffer(f.get_length()))

func decode_slot(buffer: PackedByteArray) -> Dictionary:
	if buffer.size() < 12 or buffer.size() > MAX_SLOT_BYTES: return {}
	if buffer.slice(0,4).get_string_from_ascii() != MAGIC: return {}
	if buffer.decode_u32(4) != buffer.size()-12: return {}
	var bytes := buffer.slice(12)
	if hash(bytes) != buffer.decode_u32(8): return {}
	var d = bytes_to_var(bytes)
	if not d is Dictionary or not d.get("revision") is int: return {}
	# Older slots have no lesson checklist. Keep the embedded run untouched.
	if not d.has("lessons"): d.lessons = 0
	if not d.has("intro_step"): d.intro_step = -1
	for field in data:
		if field == "revision": continue
		if typeof(d.get(field)) != typeof(data[field]): return {}
	if not d.settings.has_all(["keys","music","sfx","low_fx"]): return {}
	if not d.settings.keys is Dictionary or not d.settings.keys.has_all(DEFAULTS.keys()): return {}
	if not d.active.is_empty() and not d.active.has_all(["id","snapshot","room","title","style"]): return {}
	return d

func lesson_done(index: int) -> bool:
	return (data.lessons & (1 << index)) != 0

# The 1.3 checklist can contain arbitrary gaps. Once entry is recorded,
# resume strictly at the next step in the continuous sequence.
func save_intro(step: int, finished := -1) -> void:
	if step<=data.intro_step: return
	if finished>=0: data.lessons |= 1 << finished
	data.intro_step = step
	commit()

func commit() -> bool:
	data.revision = revision + 1
	var bytes := var_to_bytes(data)
	var buffer := MAGIC.to_ascii_buffer()
	buffer.resize(12)
	buffer.encode_u32(4,bytes.size())
	buffer.encode_u32(8,hash(bytes))
	buffer.append_array(bytes)
	if browser:
		# Save synchronously, including during pagehide. Retain the last valid
		# slot on quota failure, and keep this session playable in memory.
		persistent = browser.writeSlot(data.revision % 2,Marshalls.raw_to_base64(buffer))
		error = ""
		if persistent: revision = data.revision
		return persistent
	error = "无法写入存档，请检查磁盘空间及权限"
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK: return false
	var file := path + "." + str(data.revision % 2)
	var f := FileAccess.open(file,FileAccess.WRITE)
	if not f: return false
	f.store_buffer(buffer)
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
