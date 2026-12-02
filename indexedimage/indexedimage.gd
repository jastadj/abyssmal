class_name IndexedImage
extends RefCounted

enum IMAGE_FORMAT{FMT_8BIT = 4, FMT_4BIT_RLE = 8, FMT_5BIT_RLE = 6, FMT_4BIT = 10, INVALID = 99}

var palette_index:int = 0
var aux_palette:int = -1
var dims := Vector2i()
var hotspot := Vector2i() # used in animations
var data:Array = []
var texture:ImageTexture = null
var format:IMAGE_FORMAT = IMAGE_FORMAT.INVALID

func generate_texture() -> ImageTexture:
	# palette index goes in R, alpha 255 (same result as set_pixel(Color(idx/255, 0, 0, 1)))
	var pixel_count:int = dims.x * dims.y
	var bytes := PackedByteArray()
	bytes.resize(pixel_count * 4) # zero filled
	for i in range(pixel_count):
		bytes[i * 4] = data[i]
		bytes[i * 4 + 3] = 255
	var img:Image = Image.create_from_data(dims.x, dims.y, false, Image.FORMAT_RGBA8, bytes)
	var new_texture:ImageTexture = ImageTexture.create_from_image(img)
	texture = new_texture
	return texture

func uses_auxpalette() -> bool:
	return aux_palette >= 0 and (format == IndexedImage.IMAGE_FORMAT.FMT_4BIT or format == IndexedImage.IMAGE_FORMAT.FMT_4BIT_RLE)
