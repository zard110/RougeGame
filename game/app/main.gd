extends Node2D

func _ready() -> void:
	var label := Label.new()
	label.text = "缚风行"
	label.size = Vector2(1280,720)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var path := "res://fonts/NotoSansSC.ttf"
	if ResourceLoader.exists(path):
		label.add_theme_font_override("font", load(path))
	label.add_theme_font_size_override("font_size", 96)
	label.modulate = Color("#f9dfa7")
	add_child(label)
