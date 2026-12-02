class_name ImageArchive
extends RefCounted

enum FILE_FORMAT{INVALID, GR, TR, CR, SR, AR}

var archive_name:String = ""
var images:Array = [] # indeximages from archive

static func load_bitmap_file(filepath:String) -> ImageArchive:
	const dims := Vector2i(320,200)
	print("Loading Bitmap Image from ", filepath)
	var data:PackedByteArray = FileAccess.get_file_as_bytes(filepath)
	if !data.is_empty() and data.size() >= (dims.x * dims.y):
		var idata:Array = []
		for i in range(dims.x * dims.y):
			idata.append(data[i])
		var iimage:IndexedImage = IndexedImage.new()
		iimage.format = IndexedImage.IMAGE_FORMAT.FMT_8BIT
		iimage.data = idata
		iimage.dims = dims
		var texture:ImageTexture = iimage.generate_texture()
		if texture:
			var imgarchive:ImageArchive = ImageArchive.new()
			imgarchive.images.append(iimage)
			return imgarchive
	return null

static func load_graphics_file(filepath:String) -> ImageArchive:
	print("Loading Graphics from ", filepath)
	var data:PackedByteArray = FileAccess.get_file_as_bytes(filepath)
	if !data.is_empty():
		var imgarchive:ImageArchive = ImageArchive.new()
		var di:int = 0 # data index
		# HEADER
		var texture_size:int = 0
		var fileformat:FILE_FORMAT = data.decode_u8(di)
		di += 1
		match fileformat:
			FILE_FORMAT.GR:
				pass
			FILE_FORMAT.TR:
				texture_size = data[di]
				di += 1
			_:
				printerr("Unrecognized image file format:", fileformat)
				return null
		var image_count:int = data.decode_u16(di)
		di += 2
		
		# get image data offsets
		var offsets:Array = []
		for i in range(0, image_count):
			offsets.append(data.decode_u32(di))
			di += 4
		
		# get image at offsets
		var images_by_offset:Dictionary = {} # several entries can share one image offset
		for i in range(0, offsets.size()):
			
			# offset past end of file: null record
			if offsets[i] >= data.size():
				imgarchive.images.append(null)
				continue
			# offset already decoded: entries share the same image
			if images_by_offset.has(offsets[i]):
				imgarchive.images.append(images_by_offset[offsets[i]])
				continue
			
			# IMAGE HEADER
			var ioff:int = offsets[i]
			var image_type:IndexedImage.IMAGE_FORMAT = IndexedImage.IMAGE_FORMAT.FMT_8BIT
			var dims:=Vector2i()
			var pixel_count:int = 0
			if fileformat == FILE_FORMAT.GR:
				image_type = data.decode_u8(ioff)
				dims = Vector2i(data[ioff+1], data[ioff+2])
				ioff += 3
			elif fileformat == FILE_FORMAT.TR:
				dims = Vector2i(texture_size, texture_size)
			var aux_pal:int = -1
			var pixel_data:Array = []
			pixel_count = dims.x * dims.y
			if (image_type == IndexedImage.IMAGE_FORMAT.FMT_4BIT or
			image_type == IndexedImage.IMAGE_FORMAT.FMT_4BIT_RLE ):
				aux_pal = data[ioff]
				ioff += 1
			# data size
			var data_size:int = 0
			if fileformat == FILE_FORMAT.TR: data_size = pixel_count
			else:
				data_size = data.decode_u16(ioff)
				ioff += 2
			pixel_data.resize(pixel_count)
			pixel_data.fill(0)
			
			# if 8 bit uncompressed
			if (image_type == IndexedImage.IMAGE_FORMAT.FMT_8BIT):
				for n in range(0, data_size):
					pixel_data[n] = data.decode_u8(ioff)
					ioff += 1
			#  if 4 bit uncompressed
			elif (image_type == IndexedImage.IMAGE_FORMAT.FMT_4BIT):
				for n in range(0, data_size):
					var byte:int = data.decode_u8(ioff)
					ioff += 1
					pixel_data[(n*2)] = (byte & 0xf0) >> 4
					if( (n*2) + 1 >= pixel_count): continue
					pixel_data[(n*2)+1] = byte & 0xf
			# run length encoded
			elif (image_type == IndexedImage.IMAGE_FORMAT.FMT_4BIT_RLE or 
			image_type == IndexedImage.IMAGE_FORMAT.FMT_5BIT_RLE):
				var word_size:int = 4
				if image_type == IndexedImage.IMAGE_FORMAT.FMT_5BIT_RLE: word_size = 5
				var byte_count:int = ceili(float(data_size * word_size) / 8.0)
				pixel_data = decode_rle(data, ioff, byte_count, word_size, pixel_count)
				ioff += byte_count
			else:
				printerr("Error loading graphics file ", filepath, " at offset ", offsets[i], " : unrecognized image type ", image_type)
				return null
			
			# done with graphic
			var indexedimage:IndexedImage = IndexedImage.new()
			indexedimage.dims = dims
			indexedimage.aux_palette = aux_pal
			indexedimage.data = pixel_data
			indexedimage.format = image_type
			var texture:ImageTexture = indexedimage.generate_texture()
			if texture:
				imgarchive.images.append(indexedimage)
				images_by_offset[offsets[i]] = indexedimage
			else:
				printerr("Error generating image data from ", filepath, " at offset ", offsets[i])
				return null
		# done with file
		return imgarchive
	return null

# Reads big-endian (MSB first) words of word_size bits from a byte range.
class RLEBitReader:
	var data:PackedByteArray
	var bit_pos:int = 0
	var bit_end:int = 0
	var word_size:int = 4
	
	func _init(p_data:PackedByteArray, offset:int, byte_count:int, p_word_size:int):
		data = p_data
		word_size = p_word_size
		bit_pos = offset * 8
		bit_end = mini(offset + byte_count, data.size()) * 8
	
	func has_word() -> bool:
		return bit_end - bit_pos >= word_size
	
	func word() -> int:
		if !has_word():
			bit_pos = bit_end
			return 0
		var val:int = 0
		for i in range(word_size):
			val = (val << 1) | ((data[bit_pos >> 3] >> (7 - (bit_pos & 7))) & 1)
			bit_pos += 1
		return val
	
	func count() -> int:
		var c:int = word()
		# if count == 0, get two more words
		if c == 0:
			# note: shift by 4 bits regardless of word size (verified against UW1 data, the spec says word size)
			c = (word() << 4) | word()
			# if count is still == 0, get three more words
			if c == 0:
				var c3:int = word()
				var c4:int = word()
				var c5:int = word()
				c = (c3 << 8) | (c4 << 4) | c5
		return c

# Decodes run-length encoded pixel data (4-bit or 5-bit words) starting at offset.
# Stops once pixel_count pixels are decoded; output is always exactly pixel_count long (padded with 0).
static func decode_rle(data:PackedByteArray, offset:int, byte_count:int, word_size:int, pixel_count:int) -> Array:
	var reader := RLEBitReader.new(data, offset, byte_count, word_size)
	var pixels:Array = []
	var repeat_mode:bool = true
	
	while reader.has_word() and pixels.size() < pixel_count:
		var count:int = reader.count()
		# repeat mode
		if repeat_mode:
			# if count == 1, skip this record and do a run
			if count == 1:
				repeat_mode = false
				continue
			# if count == 2, perform multiple repeats
			elif count == 2:
				var repeats:int = reader.count()
				while repeats > 0:
					var c:int = reader.count()
					var value:int = reader.word()
					for n in range(c): pixels.append(value)
					repeats -= 1
			else:
				var value:int = reader.word()
				for n in range(count): pixels.append(value)
		# run mode
		else:
			for n in range(count): pixels.append(reader.word())
		repeat_mode = !repeat_mode
	
	# drop junk pixels past the image / pad if short
	var decoded_size:int = pixels.size()
	pixels.resize(pixel_count)
	for k in range(decoded_size, pixel_count):
		pixels[k] = 0
	return pixels
