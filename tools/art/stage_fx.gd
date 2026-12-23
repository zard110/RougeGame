extends SceneTree

# Bake the three 2560x1440 black-background plates supplied with 1.2.
# Preserve fine bristles with straight alpha before mipmapping.
func _init() -> void:
	var sand := read("sand").get_region(Rect2i(0,306,2560,790))
	sand.resize(880,272,Image.INTERPOLATE_LANCZOS)
	var cut := read("slash_ink").get_region(Rect2i(64,408,2368,624))
	cut.resize(920,244,Image.INTERPOLATE_LANCZOS)
	for image in [sand,cut]:
		var dust:bool = image==sand
		for y in image.get_height():
			for x in image.get_width():
				var c:Color = image.get_pixel(x,y)
				var a:float = maxf(c.r,maxf(c.g,c.b))
				if a<.025:
					image.set_pixel(x,y,Color.TRANSPARENT)
					continue
				var f:float = x/float(image.get_width())
				var h:float = y/float(image.get_height())
				var taper := 1.
				if dust:
					# Remove the straight ledge at the base of the sand.
					taper = smoothstep(.02,.25,f)*(1.-smoothstep(.71,.99,f))
					taper *= 1.-smoothstep(.737,.912,h)
					var value:float = c.get_luminance()/a
					c = Color(1.,value*1.23,value*1.15)
				else:
					c = Color(c.r/a,c.g/a,c.b/a)
				c.a = smoothstep(.02,.11,a)*a*taper
				image.set_pixel(x,y,c)
		save("dust" if dust else "steel",image)
	var image := read("fore")
	for i in 3:
		var strip := image.get_region(Rect2i(0,i*480+4,2560,472))
		strip.resize(1440,266,Image.INTERPOLATE_LANCZOS)
		for y in strip.get_height():
			for x in strip.get_width():
				var c := strip.get_pixel(x,y)
				var outer:float = maxf(c.r,maxf(c.g,c.b))
				c.a = smoothstep(.035,.094,outer)
				strip.set_pixel(x,y,c)
		strip.fix_alpha_edges()
		# The near lens is out of focus and never defines a collision edge.
		strip.resize(424,78,Image.INTERPOLATE_LANCZOS)
		strip.resize(1060,195,Image.INTERPOLATE_BILINEAR)
		save("border"+str(i),strip)
	quit()

func read(stem:String) -> Image:
	var source := "res://../work/atelier3/raw/"+stem+".png"
	var data := FileAccess.get_file_as_bytes(source)
	var image := Image.new()
	var error := image.load_jpg_from_buffer(data) if data[0]==255 else image.load_png_from_buffer(data)
	assert(error==OK and image.get_size()==Vector2i(2560,1440))
	image.convert(Image.FORMAT_RGBA8)
	return image

func save(stem:String,image:Image) -> void:
	var file := "res://art/stage/"+stem+".png"
	image.fix_alpha_edges()
	var error := image.save_png(file)
	assert(error==OK)
	print(file," ",image.get_size())
