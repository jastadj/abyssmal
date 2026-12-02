class_name GameDef
extends Node

enum GameType{NONE, UW1}

var game_name:String = "unnamed"
var game_type:GameType = GameType.NONE
var data_dir:String = ""

# palette files
var palette_file := String()
var aux_palette_file := String()
var light_palette_map_file := String()
var mono_palette_map_file := String()

# palettes
var palette:Palette = null
var aux_palette:AuxPalette = null
var light_palette_map:PaletteMap = null
var mono_palette_map:PaletteMap = null

# bitmap images
var bitmap_files:PackedStringArray
var bitmaps:Array[ImageArchive] = []

# graphics
var graphic_files:PackedStringArray
var graphics:Array[ImageArchive] = []

# textures
var texture_files:PackedStringArray
var textures:Array[ImageArchive] = []

# fonts
var font_files:PackedStringArray
var fonts:Array[UFont] = []

# critter animations
var critteranim_assoc_file:=String()
var critteranim_files:PackedStringArray
var critteranim:CritterAnim = null

# cutscenes (CSxxx.N00 control files and CSxxx.Nyy animations)
var cutscene_files:PackedStringArray
var cutscenes:Array[Cutscene] = []

# data loader
var _load_thread:Thread = null
var _load_failed:bool = false

signal load_binary_progress(percent:float, msg:String)
signal load_binaries_done()

static func get_uw1() -> GameDef:
	
	var gd:GameDef = GameDef.new()
	gd.game_name = "Ultima Underworld 1"
	gd.game_type = GameType.UW1
	# palettes
	gd.palette_file = "DATA/PALS.DAT"
	gd.aux_palette_file = "DATA/ALLPALS.DAT"
	gd.light_palette_map_file = "DATA/LIGHT.DAT"
	gd.mono_palette_map_file = "DATA/MONO.DAT"
	# bitmaps
	gd.bitmap_files = [
		"DATA/BLNKMAP.BYT",
		"DATA/CHARGEN.BYT",
		"DATA/CONV.BYT",
		"DATA/MAIN.BYT",
		"DATA/OPSCR.BYT",
		"DATA/PRES1.BYT",
		"DATA/PRES2.BYT",
		"DATA/WIN1.BYT",
		"DATA/WIN2.BYT"
	]
	# graphics
	gd.graphic_files = [
		"DATA/3DWIN.GR",
		"DATA/ANIMO.GR",
		"DATA/ARMOR_F.GR",
		"DATA/ARMOR_M.GR",
		"DATA/BODIES.GR",
		"DATA/BUTTONS.GR",
		"DATA/CHAINS.GR",
		"DATA/CHARHEAD.GR",
		"DATA/CHRBTNS.GR",
		"DATA/COMPASS.GR",
		"DATA/CONVERSE.GR",
		"DATA/CURSORS.GR",
		"DATA/DOORS.GR",
		"DATA/DRAGONS.GR",
		"DATA/EYES.GR",
		"DATA/FLASKS.GR",
		"DATA/GENHEAD.GR",
		"DATA/HEADS.GR",
		"DATA/INV.GR",
		"DATA/LFTI.GR",
		"DATA/OBJECTS.GR",
		"DATA/OPBTN.GR",
		"DATA/OPTB.GR",
		"DATA/OPTBTNS.GR",
		#"DATA/PANELS.GR",# some invalid type
		"DATA/POWER.GR",
		"DATA/QUESTION.GR",
		"DATA/SCRLEDGE.GR",
		"DATA/SPELLS.GR",
		"DATA/TMFLAT.GR",
		"DATA/TMOBJ.GR",
		"DATA/VIEWS.GR",
		"DATA/WEAPONS.GR"
	]
	# textures
	gd.texture_files = [
		"DATA/F16.TR",
		"DATA/F32.TR",
		"DATA/W16.TR",
		"DATA/W64.TR",
	]
	# fonts
	gd.font_files = [
		"DATA/FONT4X5P.SYS",
		"DATA/FONT5X6I.SYS",
		"DATA/FONT5X6P.SYS",
		"DATA/FONTBIG.SYS",
		"DATA/FONTBUTN.SYS",
		"DATA/FONTCHAR.SYS"
	]
	# critter animations
	gd.critteranim_assoc_file = "CRIT/ASSOC.ANM"
	gd.critteranim_files = [
		"CRIT/CR00PAGE.N00",
		"CRIT/CR00PAGE.N01",
		"CRIT/CR01PAGE.N00",
		"CRIT/CR01PAGE.N01",
		"CRIT/CR02PAGE.N00",
		"CRIT/CR02PAGE.N01",
		"CRIT/CR03PAGE.N00",
		"CRIT/CR03PAGE.N01",
		"CRIT/CR04PAGE.N00",
		"CRIT/CR04PAGE.N01",
		"CRIT/CR05PAGE.N00",
		"CRIT/CR05PAGE.N01",
		"CRIT/CR06PAGE.N00",
		"CRIT/CR06PAGE.N01",
		"CRIT/CR07PAGE.N00",
		"CRIT/CR07PAGE.N01",
		"CRIT/CR10PAGE.N00",
		"CRIT/CR10PAGE.N01",
		"CRIT/CR11PAGE.N00",
		"CRIT/CR11PAGE.N01",
		"CRIT/CR12PAGE.N00",
		"CRIT/CR12PAGE.N01",
		"CRIT/CR13PAGE.N00",
		"CRIT/CR13PAGE.N01",
		"CRIT/CR14PAGE.N00",
		"CRIT/CR14PAGE.N01",
		"CRIT/CR15PAGE.N00",
		"CRIT/CR15PAGE.N01",
		"CRIT/CR16PAGE.N00",
		"CRIT/CR16PAGE.N01",
		"CRIT/CR17PAGE.N00",
		"CRIT/CR17PAGE.N01",
		"CRIT/CR20PAGE.N00",
		"CRIT/CR20PAGE.N01",
		"CRIT/CR21PAGE.N00",
		"CRIT/CR21PAGE.N01",
		"CRIT/CR22PAGE.N00",
		"CRIT/CR22PAGE.N01",
		"CRIT/CR23PAGE.N00",
		"CRIT/CR23PAGE.N01",
		"CRIT/CR24PAGE.N00",
		"CRIT/CR24PAGE.N01",
		"CRIT/CR25PAGE.N00",
		"CRIT/CR25PAGE.N01",
		"CRIT/CR26PAGE.N00",
		"CRIT/CR26PAGE.N01",
		"CRIT/CR27PAGE.N00",
		"CRIT/CR27PAGE.N01",
		"CRIT/CR30PAGE.N00",
		"CRIT/CR30PAGE.N01",
		"CRIT/CR31PAGE.N00",
		"CRIT/CR31PAGE.N01",
		"CRIT/CR32PAGE.N00",
		"CRIT/CR32PAGE.N01",
		"CRIT/CR33PAGE.N00",
		"CRIT/CR33PAGE.N01",
		"CRIT/CR34PAGE.N00",
		"CRIT/CR34PAGE.N01",
		"CRIT/CR35PAGE.N00",
		"CRIT/CR35PAGE.N01",
		"CRIT/CR36PAGE.N00",
		"CRIT/CR36PAGE.N01",
		"CRIT/CR37PAGE.N00",
		"CRIT/CR37PAGE.N01"
	]
	# cutscenes (files marked * in "data formats.txt" 2.2.1 are missing from a "static" install, missing files are skipped)
	gd.cutscene_files = [
		"CUTS/CS000.N00",
		"CUTS/CS000.N01",
		"CUTS/CS000.N02",
		"CUTS/CS000.N03",
		"CUTS/CS000.N04",
		"CUTS/CS000.N05",
		"CUTS/CS000.N06",
		"CUTS/CS000.N07",
		"CUTS/CS000.N10",
		"CUTS/CS000.N11",
		"CUTS/CS000.N12",
		"CUTS/CS000.N13",
		"CUTS/CS000.N14",
		"CUTS/CS000.N15",
		"CUTS/CS000.N16",
		"CUTS/CS000.N17",
		"CUTS/CS000.N20",
		"CUTS/CS000.N21",
		"CUTS/CS000.N22",
		"CUTS/CS000.N23",
		"CUTS/CS000.N24",
		"CUTS/CS000.N25",
		"CUTS/CS001.N00",
		"CUTS/CS001.N01",
		"CUTS/CS001.N02",
		"CUTS/CS001.N03",
		"CUTS/CS001.N04",
		"CUTS/CS001.N05",
		"CUTS/CS001.N06",
		"CUTS/CS001.N07",
		"CUTS/CS001.N10",
		"CUTS/CS002.N00",
		"CUTS/CS002.N01",
		"CUTS/CS002.N02",
		"CUTS/CS002.N03",
		"CUTS/CS002.N04",
		"CUTS/CS003.N00",
		"CUTS/CS003.N01",
		"CUTS/CS003.N02",
		"CUTS/CS011.N00",
		"CUTS/CS011.N01",
		"CUTS/CS012.N00",
		"CUTS/CS012.N01",
		"CUTS/CS013.N00",
		"CUTS/CS013.N01",
		"CUTS/CS014.N00",
		"CUTS/CS014.N01",
		"CUTS/CS015.N00",
		"CUTS/CS015.N01",
		"CUTS/CS030.N00",
		"CUTS/CS031.N00",
		"CUTS/CS032.N00",
		"CUTS/CS033.N00",
		"CUTS/CS034.N00",
		"CUTS/CS035.N00",
		"CUTS/CS036.N00",
		"CUTS/CS037.N00",
		"CUTS/CS040.N00",
		"CUTS/CS041.N00",
		"CUTS/CS400.N00",
		"CUTS/CS400.N01",
		"CUTS/CS401.N00",
		"CUTS/CS401.N01",
		"CUTS/CS402.N00",
		"CUTS/CS402.N01",
		"CUTS/CS403.N00",
		"CUTS/CS403.N01",
		"CUTS/CS403.N02",
		"CUTS/CS404.N00",
		"CUTS/CS404.N01",
		"CUTS/CS410.N00",
		"CUTS/CS410.N01"
	]
	
	return gd

func is_loading() -> bool:
	return _load_thread != null and _load_thread.is_alive()
	
func load_failed() -> bool:
	return _load_failed

func load_binaries():
	if _load_thread:
		_load_thread.wait_to_finish()
	_load_thread = Thread.new()
	_load_thread.start(_load_binaries_thread)

func _load_component_start(component:String, progress:float):
	print("Loading binary for ", component, "...")
	load_binary_progress.emit(progress, str("Loading ", component, "..."))

func _load_component_fail(component:String):
	_load_failed = true
	printerr(component, " failed to load.")

# find a cutscene by name (CSxxx), adding it if it doesn't exist yet
func _get_cutscene(cutscene_name:String) -> Cutscene:
	for cutscene in cutscenes:
		if cutscene.cutscene_name == cutscene_name: return cutscene
	var cutscene:Cutscene = Cutscene.new()
	cutscene.cutscene_name = cutscene_name
	cutscenes.append(cutscene)
	return cutscene

func _load_binaries_thread():
	var current_step:int = 0
	var steps:Array = []
	steps.append(palette_file)
	steps.append(aux_palette_file)
	steps.append(light_palette_map_file)
	steps.append(mono_palette_map_file)
	for bitmap_file in bitmap_files:
		steps.append(bitmap_file)
	for graphics_file in graphic_files:
		steps.append(graphics_file)
	for texture_file in texture_files:
		steps.append(texture_file)
	for font_file in font_files:
		steps.append(font_file)
	steps.append(critteranim_assoc_file)
	for crit in critteranim_files:
		steps.append(str(crit))
	for cut in cutscene_files:
		steps.append(str(cut))
	
	_load_failed = false
	
	# reset previously loaded data so a reload doesn't append duplicates
	palette = null
	aux_palette = null
	light_palette_map = null
	mono_palette_map = null
	bitmaps = []
	graphics = []
	textures = []
	fonts = []
	critteranim = null
	cutscenes = []
	
	while !_load_failed:
		var handled_step:bool = true
		_load_component_start(steps[current_step], float(current_step) / float(steps.size()))
		
		# Palettes
		if steps[current_step] == palette_file:
			palette = Palette.load_from_binary(str(data_dir, "/", palette_file))
			if palette == null: _load_component_fail(steps[current_step])
			else:
				if !palette.generate_texture(): _load_component_fail(steps[current_step])
				else:
					print("Generated texture for ", steps[current_step])
		
		# Aux Palettes
		elif steps[current_step] == aux_palette_file:
			aux_palette = AuxPalette.load_from_binary(str(data_dir, "/", aux_palette_file))
			if aux_palette == null: _load_component_fail(steps[current_step])
			else:
				if !aux_palette.generate_texture(): _load_component_fail(steps[current_step])
				else:
					print("Generated texture for ", steps[current_step])
			
		# Light Palette Map
		elif steps[current_step] == light_palette_map_file:
			light_palette_map = PaletteMap.load_from_binary(str(data_dir, "/", light_palette_map_file))
			if light_palette_map == null: _load_component_fail(steps[current_step])
			else:
				if !light_palette_map.generate_texture(palette): _load_component_fail(steps[current_step])
				else:
					print("Generated texture for ", steps[current_step])
		
		# Mono Palette Map
		elif steps[current_step] == mono_palette_map_file:
			mono_palette_map = PaletteMap.load_from_binary(str(data_dir, "/", mono_palette_map_file))
			if mono_palette_map == null: _load_component_fail(steps[current_step])
			else:
				if !mono_palette_map.generate_texture(palette): _load_component_fail(steps[current_step])
				else:
					print("Generated texture for ", steps[current_step])
		
		# Bitmap Files
		elif bitmap_files.has(steps[current_step]):
			var imgarchive:ImageArchive = ImageArchive.load_bitmap_file(str(data_dir, "/", steps[current_step]))
			if imgarchive == null: _load_component_fail(steps[current_step])
			else:
				imgarchive.archive_name = steps[current_step]
				bitmaps.append(imgarchive)
				if game_type == GameType.UW1:
					var p:int = 0
					match steps[current_step]:
						"DATA/BLNKMAP.BYT": p = 1
						"DATA/CHARGEN.BYT": p = 3
						"DATA/OPSCR.BYT": p = 2
						"DATA/PRES1.BYT": p = 5
						"DATA/PRES2.BYT": p = 5
						"DATA/WIN1.BYT": p = 7
						"DATA/WIN2.BYT": p = 7
						_: p = 0
					for img in imgarchive.images:
						if img: img.palette_index = p
		
		# Graphics Files
		elif graphic_files.has(steps[current_step]):
			var imgarchive:ImageArchive = ImageArchive.load_graphics_file(str(data_dir, "/", steps[current_step]))
			if imgarchive == null: _load_component_fail(steps[current_step])
			else:
				imgarchive.archive_name = steps[current_step]
				graphics.append(imgarchive)
		
		# Texture Files
		elif texture_files.has(steps[current_step]):
			var imgarchive:ImageArchive = ImageArchive.load_graphics_file(str(data_dir, "/", steps[current_step]))
			if imgarchive == null: _load_component_fail(steps[current_step])
			else:
				imgarchive.archive_name = steps[current_step]
				textures.append(imgarchive)
		
		# Font Files
		elif font_files.has(steps[current_step]):
			var newfont = UFont.load_from_binary(str(data_dir, "/", steps[current_step]))
			if newfont == null: _load_component_fail(steps[current_step])
			else:
				newfont.font_name = steps[current_step]
				fonts.append(newfont)
		
		# Critter Animations
		elif critteranim_assoc_file == steps[current_step]:
			critteranim = CritterAnim.load_assoc_from_binary(str(data_dir, "/", steps[current_step]))
			if critteranim == null: _load_component_fail(steps[current_step])
		elif critteranim_files.has(steps[current_step]):
			if critteranim:
				var anim:CritterAnim.Anim = critteranim.load_anim_from_binary(str(data_dir, "/", steps[current_step]))
				if anim == null: _load_component_fail(steps[current_step])
				else:
					critteranim.anims.append(anim)
			else:
				_load_component_fail(steps[current_step])
				printerr("Unable to load critter animation, critteranim is null!")
		
		# Cutscenes
		elif cutscene_files.has(steps[current_step]):
			var filepath:String = str(data_dir, "/", steps[current_step])
			if !FileAccess.file_exists(filepath):
				print("Cutscene file ", steps[current_step], " not found, skipping.")
			else:
				var fname:String = steps[current_step].get_file().to_upper()
				var cutscene:Cutscene = _get_cutscene(fname.get_basename())
				if fname.get_extension() == "N00":
					cutscene.control_file = steps[current_step]
					cutscene.control_data = Cutscene.load_control_from_binary(filepath)
					if cutscene.control_data.is_empty(): _load_component_fail(steps[current_step])
				else:
					var anim:Cutscene.Anim = Cutscene.load_anim_from_binary(filepath)
					if anim == null: _load_component_fail(steps[current_step])
					else:
						cutscene.anims.append(anim)
		else:
			handled_step = false
		
		# unhandled step?
		if !handled_step: printerr("Load binaries error, unhandled step: ", steps[current_step])
		
		# done?
		current_step += 1
		
		if current_step >= steps.size():
			break;
	
	# Done
	load_binary_progress.emit( 1.0, "Done.")
	load_binaries_done.emit()
	
