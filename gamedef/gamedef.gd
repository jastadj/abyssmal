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

# weapon animations (frames come from the graphics file, so it must be in graphic_files or it is loaded again)
var weaponanim_aux_palette_file := String()
var weaponanim_position_file := String()
var weaponanim_frames_file := String()
var weaponanim:WeaponAnim = null

# levels (LEV.ARK, one load step per level)
var level_file := String()
var level_count:int = 0
var levels:Array[Level] = []

# game strings, keyed by language ("english", ...) so more languages can be added later
const DEFAULT_LANGUAGE:String = "english"
var string_files:Dictionary = {} # language -> file path
var strings:Dictionary = {} # language -> StringPack

# object class properties (OBJECTS.DAT), see ObjectData for the table layout
var object_data_file := String()
var object_data:Dictionary = {} # table name -> table Dictionary

# object combining recipes (CMB.DAT), see ObjectCombine
var object_combine_file := String()
var object_combine:ObjectCombine = null

# common object properties (COMOBJ.DAT), see CommonObjectData
var common_object_data_file := String()
var common_object_data:CommonObjectData = null

# converted abyssmal data (object / mob master lists and levels), built from the raw data above as the last load step
const ABYSSMAL_STEP:String = "abyssmal data (conversion)"
var abyssmal:AbyssmalData = null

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
	# weapon animations
	gd.weaponanim_aux_palette_file = "DATA/WEAPONS.CM"
	gd.weaponanim_position_file = "DATA/WEAPONS.DAT"
	gd.weaponanim_frames_file = "DATA/WEAPONS.GR"
	# levels
	gd.level_file = "DATA/LEV.ARK"
	gd.level_count = Level.UW1_LEVEL_COUNT
	# strings
	gd.string_files = {
		"english": "DATA/STRINGS.PAK"
	}
	# object data
	gd.object_data_file = "DATA/OBJECTS.DAT"
	# object combining recipes
	gd.object_combine_file = "DATA/CMB.DAT"
	# common object properties
	gd.common_object_data_file = "DATA/COMOBJ.DAT"
	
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

# load step name for the weapon animation frames, kept distinct from the graphics file step of the same file
func _weaponanim_frames_step() -> String:
	return str(weaponanim_frames_file, " (weapon animation frames)")

# load step name for a level (0 based), one step per level in the level file
func _level_step(level_index:int) -> String:
	return str(level_file, " (level ", level_index + 1, ")")

# load step name for a language's string file
func _strings_step(language:String) -> String:
	return str(string_files[language], " (", language, " strings)")

# get the strings for a language, falling back to the default language
func get_strings(language:String = DEFAULT_LANGUAGE) -> StringPack:
	if strings.has(language): return strings[language]
	return strings.get(DEFAULT_LANGUAGE, null)

# get a single string (block number, string index) for a language
func get_string(block:int, index:int, language:String = DEFAULT_LANGUAGE) -> String:
	var pack:StringPack = get_strings(language)
	if pack == null: return ""
	return pack.get_string(block, index)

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
	if !weaponanim_aux_palette_file.is_empty():
		steps.append(weaponanim_aux_palette_file)
		steps.append(weaponanim_position_file)
		steps.append(_weaponanim_frames_step())
	var level_steps:Dictionary = {} # step name -> level index
	if !level_file.is_empty():
		for i in range(level_count):
			level_steps[_level_step(i)] = i
			steps.append(_level_step(i))
	var level_data:PackedByteArray = PackedByteArray() # LEV.ARK, read once for all level steps
	var string_steps:Dictionary = {} # step name -> language
	for language in string_files:
		string_steps[_strings_step(language)] = language
		steps.append(_strings_step(language))
	if !object_data_file.is_empty():
		steps.append(object_data_file)
	if !object_combine_file.is_empty():
		steps.append(object_combine_file)
	if !common_object_data_file.is_empty():
		steps.append(common_object_data_file)
	steps.append(ABYSSMAL_STEP)
	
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
	weaponanim = null
	levels = []
	strings = {}
	object_data = {}
	object_combine = null
	common_object_data = null
	abyssmal = null
	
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
					# cutscene animations are the slowest files to decode, so report progress per frame
					var step_name:String = steps[current_step]
					var step_start:float = float(current_step) / float(steps.size())
					var step_size:float = 1.0 / float(steps.size())
					var on_progress:Callable = func(done:int, total:int) -> void:
						var percent:float = step_start + step_size * float(done) / float(maxi(total, 1))
						load_binary_progress.emit(percent, str("Loading ", step_name, " (frame ", done, "/", total, ")..."))
					var anim:Cutscene.Anim = Cutscene.load_anim_from_binary(filepath, on_progress)
					if anim == null: _load_component_fail(steps[current_step])
					else:
						cutscene.anims.append(anim)
		
		# Weapon Animations
		elif !weaponanim_aux_palette_file.is_empty() and steps[current_step] == weaponanim_aux_palette_file:
			weaponanim = WeaponAnim.new()
			if !weaponanim.load_aux_palettes_from_binary(str(data_dir, "/", steps[current_step])): _load_component_fail(steps[current_step])
		elif !weaponanim_position_file.is_empty() and steps[current_step] == weaponanim_position_file:
			if weaponanim == null or !weaponanim.load_positions_from_binary(str(data_dir, "/", steps[current_step])): _load_component_fail(steps[current_step])
		elif !weaponanim_frames_file.is_empty() and steps[current_step] == _weaponanim_frames_step():
			# reuse the already decoded graphics archive, load the file if it isn't one of the graphics files
			var imgarchive:ImageArchive = null
			for archive in graphics:
				if archive.archive_name == weaponanim_frames_file:
					imgarchive = archive
					break
			if imgarchive == null:
				imgarchive = ImageArchive.load_graphics_file(str(data_dir, "/", weaponanim_frames_file))
				if imgarchive: imgarchive.archive_name = weaponanim_frames_file
			if weaponanim == null or !weaponanim.set_frames_from_archive(imgarchive): _load_component_fail(steps[current_step])
		
		# Levels
		elif level_steps.has(steps[current_step]):
			if level_data.is_empty():
				level_data = FileAccess.get_file_as_bytes(str(data_dir, "/", level_file))
			var level_index:int = level_steps[steps[current_step]]
			var level:Level = null
			if !level_data.is_empty(): level = Level.load_from_ark_data(level_data, level_index)
			if level == null: _load_component_fail(steps[current_step])
			else:
				levels.append(level)
		
		# Strings
		elif string_steps.has(steps[current_step]):
			var language:String = string_steps[steps[current_step]]
			var step_name:String = steps[current_step]
			var step_start:float = float(current_step) / float(steps.size())
			var step_size:float = 1.0 / float(steps.size())
			var on_progress:Callable = func(done:int, total:int) -> void:
				var percent:float = step_start + step_size * float(done) / float(maxi(total, 1))
				load_binary_progress.emit(percent, str("Loading ", step_name, " (block ", done, "/", total, ")..."))
			var pack:StringPack = StringPack.load_from_binary(str(data_dir, "/", string_files[language]), on_progress)
			if pack == null: _load_component_fail(steps[current_step])
			else:
				strings[language] = pack
		
		# Object Data
		elif !object_data_file.is_empty() and steps[current_step] == object_data_file:
			var tables:Dictionary = ObjectData.load_from_binary(str(data_dir, "/", object_data_file))
			if tables.is_empty(): _load_component_fail(steps[current_step])
			else:
				object_data = tables
		
		# Object Combining Recipes
		elif !object_combine_file.is_empty() and steps[current_step] == object_combine_file:
			object_combine = ObjectCombine.load_from_binary(str(data_dir, "/", object_combine_file))
			if object_combine == null: _load_component_fail(steps[current_step])
		
		# Common Object Properties
		elif !common_object_data_file.is_empty() and steps[current_step] == common_object_data_file:
			common_object_data = CommonObjectData.load_from_binary(str(data_dir, "/", common_object_data_file))
			if common_object_data == null: _load_component_fail(steps[current_step])
		
		# Abyssmal conversion (always the last step, everything it reads is loaded by now)
		elif steps[current_step] == ABYSSMAL_STEP:
			abyssmal = AbyssmalConverter.convert_gamedef(self)
			if abyssmal == null: _load_component_fail(steps[current_step])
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
	
