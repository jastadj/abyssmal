class_name CritterAnim
extends RefCounted

class AnimInfo:
	var name := String()

class NPCInfo:
	var anim:int = 0
	var auxpal:int = 0

class Anim:
	class AnimSegment:
		var frame_indices:Array[int] = []
	var file_name:String = ""
	var anim_index:int = -1 # XX in CrXXpage.nYY (octal)
	var page:int = 0 # YY in CrXXpage.nYY (octal)
	var base_slot:int = 0 # slot number of segments[0]
	var segments:Array[AnimSegment] = [] # indexed by slot - base_slot (null for unused slots)
	var frames:Array[IndexedImage] = []
	var aux_pals:Array[Array] = [] # array of array of 32 byte aux pal indices
	var aux_pal_texture:ImageTexture = null # 32 x aux_pals.size(), palette #0 index in R
	
	func generate_textures():
		for img in frames:
			if img and img.dims.x > 0 and img.dims.y > 0: img.generate_texture()
		aux_pal_texture = null
		if aux_pals.is_empty(): return
		var auximg:Image = Image.create(32, aux_pals.size(), false, Image.FORMAT_RGBA8)
		for y in range(aux_pals.size()):
			for x in range(32):
				auximg.set_pixel(x, y, Color(float(aux_pals[y][x]) / 255.0, 0, 0))
		aux_pal_texture = ImageTexture.create_from_image(auximg)

var animinfos:Array[AnimInfo] = []
var npcinfos:Array[NPCInfo] = []
var anims:Array[Anim] = [] # every loaded page, in load order

static func load_assoc_from_binary(filepath:String) -> CritterAnim:
	var critteranimmap:CritterAnim = null
	print("Loading CritterAnimMap from ", filepath)
	var data:PackedByteArray = FileAccess.get_file_as_bytes(filepath)
	if !data.is_empty():
		var critteranim:CritterAnim = CritterAnim.new()
		var animinfos:Array[AnimInfo] = []
		# load anim infos for 32 animations
		for i in range(32):
			var aname:PackedByteArray = data.slice(i*8, (i*8)+8)
			var anim:AnimInfo = AnimInfo.new()
			anim.name = aname.get_string_from_ascii()
			critteranim.animinfos.append(anim)
		# load npc infos for 64 npc types
		for i in range(64):
			var npcinfo:NPCInfo = NPCInfo.new()
			npcinfo.anim = data.decode_u8(0x100 + (i * 2) + 0)
			npcinfo.auxpal = data.decode_u8(0x100 + (i * 2) + 1)
			print("npc info ", i, ", anim ", npcinfo.anim)
			critteranim.npcinfos.append(npcinfo)
		print("CritterAnim associating ", critteranim.animinfos.size(), " animations for ", critteranim.npcinfos.size(), " NPCs.")
		return critteranim
	return null

func load_anim_from_binary(filepath:String) -> Anim:
	print("Loading CritterAnim from ", filepath)
	var data:PackedByteArray = FileAccess.get_file_as_bytes(filepath)
	var anim:Anim = null
	if !data.is_empty():
		var anim_base_slot:int = data.decode_u8(0)
		var anim_slot_count:int = data.decode_u8(1)
		var anim_segment_indices = []
		var aux_pal_count
		var frame_offset_count
		var frame_compression_type
		var frame_offsets = []
		anim = Anim.new()
		anim.file_name = filepath.get_file()
		anim.base_slot = anim_base_slot
		# CrXXpage.nYY, XX and YY are octal
		var fname:String = anim.file_name.to_upper()
		if fname.length() >= 12 and fname.begins_with("CR"):
			anim.anim_index = fname.substr(2, 1).to_int() * 8 + fname.substr(3, 1).to_int()
			anim.page = fname.substr(10, 1).to_int() * 8 + fname.substr(11, 1).to_int()
		
		# slot -> segment index list starts at offset 2 (nslot bytes)
		var di:int = 2
		
		# get the animation segment indices
		for i in range(anim_slot_count):
			var aindex = data.decode_u8(di)
			di += 1
			# invalid anim slots are 0xff
			if (aindex == 0xff): aindex = null
			anim_segment_indices.push_back(aindex)
		
		# number of anim segments follows the slot list (at nslot+2)
		var segment_count:int = data.decode_u8(di)
		di += 1
		
		# get the animation frame indices (8 frames per anim segment, padded with 0xff)
		var segment_list:Array[Anim.AnimSegment] = []
		for s in range(segment_count):
			var newseg:Anim.AnimSegment = Anim.AnimSegment.new()
			for n in range(0, 8):
				var frame_index = data.decode_u8(di)
				di += 1
				# unused frames padded with 0xff
				if(frame_index != 0xff):
					newseg.frame_indices.push_back(frame_index)
			segment_list.push_back(newseg)
		
		# map each slot to its segment by index value (null for unused slots)
		for aindex in anim_segment_indices:
			if aindex == null or aindex >= segment_list.size():
				anim.segments.push_back(null)
			else:
				anim.segments.push_back(segment_list[aindex])
		
		# get the aux palettes (32)
		aux_pal_count = data.decode_u8(di)
		di += 1
		for i in range(0,aux_pal_count):
			var auxpal:Array = []
			for n in range(0,32):
				auxpal.push_back(data.decode_u8(di))
				di += 1
			anim.aux_pals.push_back(auxpal)
		
		# get the frame offset count
		frame_offset_count = data.decode_u8(di)
		di += 1
		# get the image compression type
		frame_compression_type = data.decode_u8(di)
		di += 1
		# get frame offsets
		for i in range(0, frame_offset_count):
			frame_offsets.push_back(data.decode_u16(di))
			di += 2
		
		# get frame image data at each offset
		for foffset in frame_offsets:
			di = foffset
			var img:IndexedImage = IndexedImage.new()
			var wordsize:int = 4
			# dimensions
			img.dims = Vector2i(data.decode_u8(di), data.decode_u8(di+1))
			di += 2
			# hotspot
			img.hotspot = Vector2i(data.decode_u8(di), data.decode_u8(di+1))
			di += 2
			# format
			img.format = data.decode_u8(di)
			di += 1
			# word size comes from each frame's own format byte (the file header byte always says 06)
			if img.format == IndexedImage.IMAGE_FORMAT.FMT_5BIT_RLE: wordsize = 5
			elif img.format == IndexedImage.IMAGE_FORMAT.FMT_4BIT_RLE: wordsize = 4
			else:
				printerr("Unrecognized critter frame format ", img.format, " in ", filepath, " at offset ", foffset)
				anim.frames.push_back(null)
				continue
			# data
			var data_size:int = data.decode_u16(di)
			di += 2
			var bytecount:int = ceili(float(data_size * wordsize) / 8.0)
			# uncompress (result is exactly width*height pixels)
			img.data = ImageArchive.decode_rle(data, di, bytecount, wordsize, img.dims.x * img.dims.y)
			di += bytecount
			anim.frames.push_back(img)
		anim.generate_textures()
	return anim
