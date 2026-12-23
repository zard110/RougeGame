extends SceneTree

# Godot 4.8 losslessly re-encodes the already-compressed WebP stage art.
# Reuse the original bitstream if both decode to the exact same pixels.
# This runs only in a disposable web export project.
func _initialize() -> void:
    var count := 0
    var saved := 0
    for name in DirAccess.get_files_at("res://art/stage"):
        if not name.ends_with(".webp"):
            continue
        var path := "res://art/stage/" + name
        var config := ConfigFile.new()
        if config.load(path + ".import") != OK:
            quit(1)
            return
        var target: String = config.get_value("remap", "path")
        if not target.begins_with("res://.godot/imported/") or not target.ends_with(".ctex"):
            quit(1)
            return
        var texture := FileAccess.get_file_as_bytes(target)
        var source := FileAccess.get_file_as_bytes(path)
        if not can_reuse(texture, source):
            push_warning("Keeping imported texture: " + name)
            continue
        var output := FileAccess.open(target, FileAccess.WRITE)
        output.store_buffer(texture.slice(0, 52))
        output.store_32(source.size())
        output.store_buffer(source)
        output.close()
        var probe := CompressedTexture2D.new()
        if probe.load(target) != OK or probe.get_size() != Vector2(1920, 1080):
            quit(1)
            return
        saved += texture.size() - 56 - source.size()
        count += 1
    print("STAGE_OK ", count, " reused WebP images, ", saved, " bytes saved")
    quit()

func can_reuse(texture: PackedByteArray, source: PackedByteArray) -> bool:
    # GST2 v1 with a single WEBP image, no mipmaps.
    if texture.slice(0, 4).get_string_from_ascii() != "GST2" or texture.decode_u32(4) != 1:
        return false
    if texture.decode_u32(36) != 2 or texture.decode_u32(44) != 0 or texture.decode_u32(52) + 56 != texture.size():
        return false
    var a := Image.new()
    var b := Image.new()
    if a.load_webp_from_buffer(texture.slice(56)) != OK or b.load_webp_from_buffer(source) != OK:
        return false
    a.convert(Image.FORMAT_RGBA8)
    b.convert(Image.FORMAT_RGBA8)
    return a.get_size() == b.get_size() and a.get_data() == b.get_data()
