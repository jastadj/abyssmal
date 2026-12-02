class_name Cutscene
extends RefCounted

# A cutscene is the group of files CSxxx.Nyy in the CUTS folder (see "data formats.txt" 2.2.1 and 3.7).
#   CSxxx.N00 is the control file. Its format is undocumented, so it is kept as raw bytes.
#   Every other CSxxx.Nyy is a DeluxePaint Animator "large page file" (LPF ANIM).
#
# LPF layout:
#   0x000  128 byte header ("LPF ", page count, record count, "ANIM", width, height, ... frame count, fps)
#   0x080  128 bytes of color cycling info (unused in uw1)
#   0x100  palette, 256 x (blue, green, red, pad), intensities 0..255
#   0x500  256 large page descriptors (first record, record count, byte count), 6 bytes each
#   0xB00  large pages, 64k each. A page is: descriptor (6), empty (2), record count x u16 record lengths, record data
# Records are full frames (the first) or deltas against the previous frame, run/skip/dump compressed.
# Pages are not stored in record order (CS011.N01 has records 2..9 in page 0 and 0..1 in page 1),
# so the page holding a record is found through the descriptor table.

const LPF_PALETTE_OFFSET:int = 0x100
const LPF_PAGE_TABLE_OFFSET:int = 0x500
const LPF_PAGES_OFFSET:int = 0xB00
const LPF_PAGE_SIZE:int = 0x10000
const LPF_PAGE_HEADER_SIZE:int = 8 # descriptor (6) + empty (2)
const LPF_RECORD_HEADER_SIZE:int = 4

class Anim:
	var file_name:String = "" # e.g. CS000.N01
	var width:int = 0
	var height:int = 0
	var fps:int = 0
	var palette:Array[Color] = []
	var palette_texture:ImageTexture = null # 256 x 1, RGBA
	var frames:Array[PackedByteArray] = [] # fully decoded frames, width*height palette indices each
	var _textures:Array = [] # frame textures, built on first use

	func generate_palette_texture():
		var img:Image = Image.create(256, 1, false, Image.FORMAT_RGBA8)
		for i in range(palette.size()):
			img.set_pixel(i, 0, palette[i])
		palette_texture = ImageTexture.create_from_image(img)

	# Palette index in the red channel (FORMAT_R8). Built on first use, since there are ~1200 frames in uw1.
	func get_frame_texture(index:int) -> ImageTexture:
		if index < 0 or index >= frames.size(): return null
		if _textures.size() != frames.size(): _textures.resize(frames.size())
		if _textures[index] == null:
			var img:Image = Image.create_from_data(width, height, false, Image.FORMAT_R8, frames[index])
			_textures[index] = ImageTexture.create_from_image(img)
		return _textures[index]

var cutscene_name:String = "" # e.g. CS000
var control_file:String = "" # CSxxx.N00, empty if not loaded
var control_data:PackedByteArray = PackedByteArray()
var anims:Array[Anim] = [] # in load order (N01, N02, ...)

static func load_control_from_binary(filepath:String) -> PackedByteArray:
	print("Loading Cutscene control file from ", filepath)
	return FileAccess.get_file_as_bytes(filepath)

# progress_callback (optional) is called as progress_callback.call(frames_done:int, frame_count:int) while decoding
static func load_anim_from_binary(filepath:String, progress_callback:Callable = Callable()) -> Anim:
	print("Loading Cutscene animation from ", filepath)
	var data:PackedByteArray = FileAccess.get_file_as_bytes(filepath)
	if data.size() < LPF_PAGES_OFFSET:
		printerr("Cutscene animation ", filepath, " is too small (", data.size(), " bytes)")
		return null
	if data.slice(0, 4).get_string_from_ascii() != "LPF " or data.slice(0x10, 0x14).get_string_from_ascii() != "ANIM":
		printerr("Cutscene animation ", filepath, " is not an LPF ANIM file")
		return null

	var anim:Anim = Anim.new()
	anim.file_name = filepath.get_file()
	var page_count:int = data.decode_u16(0x06)
	var record_count:int = data.decode_u32(0x08)
	anim.width = data.decode_u16(0x14)
	anim.height = data.decode_u16(0x16)
	anim.fps = data.decode_u16(0x44)

	# palette (blue, green, red, pad)
	for i in range(256):
		var p:int = LPF_PALETTE_OFFSET + i * 4
		anim.palette.append(Color(data[p + 2] / 255.0, data[p + 1] / 255.0, data[p + 0] / 255.0, 1.0))
	anim.generate_palette_texture()

	# large page descriptors
	var pages:Array = [] # [first record, record count]
	for i in range(page_count):
		var p:int = LPF_PAGE_TABLE_OFFSET + i * 6
		pages.append([data.decode_u16(p), data.decode_u16(p + 2)])

	# decode every record in order, each one on top of the previous frame
	var buf := PackedByteArray()
	buf.resize(anim.width * anim.height)
	for r in range(record_count):
		var page_index:int = -1
		for i in range(pages.size()):
			if r >= pages[i][0] and r < pages[i][0] + pages[i][1]:
				page_index = i
				break
		if page_index < 0:
			printerr("Cutscene animation ", filepath, " record ", r, " is not in any large page")
			return null
		var page_offset:int = LPF_PAGES_OFFSET + page_index * LPF_PAGE_SIZE
		var page_records:int = pages[page_index][1]
		var lengths_offset:int = page_offset + LPF_PAGE_HEADER_SIZE
		var rec_offset:int = lengths_offset + page_records * 2
		var local:int = r - pages[page_index][0]
		for i in range(local):
			rec_offset += data.decode_u16(lengths_offset + i * 2)
		var rec_length:int = data.decode_u16(lengths_offset + local * 2)
		# zero length record = frame unchanged
		if rec_length >= LPF_RECORD_HEADER_SIZE:
			var rec_end:int = mini(rec_offset + rec_length, data.size())
			var flag:int = data[rec_offset + 1]
			var start:int = rec_offset + LPF_RECORD_HEADER_SIZE
			if flag != 0:
				# extra offset, must be even
				var extra:int = data.decode_u16(rec_offset + 2)
				start += extra + (extra & 1)
			decode_record(data, start, rec_end, buf)
		anim.frames.append(buf.duplicate())
		if progress_callback.is_valid(): progress_callback.call(r + 1, record_count)

	print("Cutscene animation ", anim.file_name, ": ", anim.width, "x", anim.height, ", ", anim.frames.size(), " frames, ", anim.fps, " fps")
	return anim

# Run/skip/dump decoder ("data formats.txt" 3.7). Writes into buf, which still holds the previous frame.
static func decode_record(data:PackedByteArray, pos:int, end:int, buf:PackedByteArray) -> void:
	var size:int = buf.size()
	var o:int = 0
	while pos < end:
		var cnt:int = data[pos]
		pos += 1
		if cnt == 0:
			# short run: count, pixel
			var n:int = mini(data[pos], size - o)
			var v:int = data[pos + 1]
			pos += 2
			for i in range(n): buf[o + i] = v
			o += maxi(n, 0)
		elif cnt < 0x80:
			# short dump
			var n:int = mini(cnt, size - o)
			for i in range(n): buf[o + i] = data[pos + i]
			o += maxi(n, 0)
			pos += cnt
		else:
			cnt &= 0x7f
			if cnt != 0:
				# short skip
				o += cnt
			else:
				# long operation
				var v:int = data.decode_u16(pos)
				pos += 2
				if v == 0:
					break
				elif v < 0x8000:
					o += v # long skip
				else:
					v &= 0x7fff
					if v >= 0x4000:
						# long run
						var n:int = mini(v - 0x4000, size - o)
						var px:int = data[pos]
						pos += 1
						for i in range(n): buf[o + i] = px
						o += maxi(n, 0)
					else:
						# long dump
						var n:int = mini(v, size - o)
						for i in range(n): buf[o + i] = data[pos + i]
						o += maxi(n, 0)
						pos += v
