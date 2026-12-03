extends Node2D

enum DataEditor{NONE, PALETTES, BITMAPS, GRAPHICS, TEXTURES, FONTS, CRITTERS, CUTSCENES, WEAPONS, LEVELS, STRINGS, OBJECTDATA, OBJECTCOMBINE, SHADER, UI, ABYSSMAL_OBJECTS, ABYSSMAL_MOBS, ABYSSMAL_LEVELS}

var games:Array = []
var cur_game:GameDef = GameDef.new()

func build_game_list():
	%OptionButtonGame.clear()
	games.clear()
	# game list
	games.append(GameDef.get_uw1())
	for game:GameDef in games:
		%OptionButtonGame.add_item(game.game_name, %OptionButtonGame.item_count)
	_on_option_button_game_item_selected(0)

func set_editor(editor:DataEditor):
	for child in %PanelContainerEditor.get_children():
		child.queue_free()
	var new_dlg = null
	match editor:
		DataEditor.PALETTES:
			new_dlg = preload("res://editors/palette_editor.tscn").instantiate()
			new_dlg.palette = cur_game.palette
			new_dlg.aux_palette = cur_game.aux_palette
			new_dlg.light_palmap = cur_game.light_palette_map
			new_dlg.mono_palmap = cur_game.mono_palette_map
		DataEditor.BITMAPS:
			new_dlg = preload("res://editors/image_editor.tscn").instantiate()
			new_dlg.palette = cur_game.palette
			new_dlg.auxpalette = cur_game.aux_palette
			new_dlg.mapper = cur_game.light_palette_map
			new_dlg.images = cur_game.bitmaps
		DataEditor.GRAPHICS:
			new_dlg = preload("res://editors/image_editor.tscn").instantiate()
			new_dlg.palette = cur_game.palette
			new_dlg.auxpalette = cur_game.aux_palette
			new_dlg.mapper = cur_game.light_palette_map
			new_dlg.images = cur_game.graphics
		DataEditor.TEXTURES:
			new_dlg = preload("res://editors/image_editor.tscn").instantiate()
			new_dlg.palette = cur_game.palette
			new_dlg.auxpalette = cur_game.aux_palette
			new_dlg.mapper = cur_game.light_palette_map
			new_dlg.images = cur_game.textures
		DataEditor.FONTS:
			new_dlg = preload("res://editors/font_editor.tscn").instantiate()
			new_dlg.palette = cur_game.palette
			new_dlg.fonts = cur_game.fonts
		DataEditor.CRITTERS:
			new_dlg = preload("res://editors/critter_anim_editor.tscn").instantiate()
			new_dlg.palette = cur_game.palette
			new_dlg.critteranim = cur_game.critteranim
		DataEditor.CUTSCENES:
			new_dlg = preload("res://editors/cutscene_editor.tscn").instantiate()
			new_dlg.cutscenes = cur_game.cutscenes
		DataEditor.WEAPONS:
			new_dlg = preload("res://editors/weapon_anim_editor.tscn").instantiate()
			new_dlg.palette = cur_game.palette
			new_dlg.weaponanim = cur_game.weaponanim
		DataEditor.LEVELS:
			new_dlg = preload("res://editors/level_editor.tscn").instantiate()
			new_dlg.palette = cur_game.palette
			new_dlg.textures = cur_game.textures
			new_dlg.levels = cur_game.levels
		DataEditor.STRINGS:
			new_dlg = preload("res://editors/strings_editor.tscn").instantiate()
			new_dlg.strings = cur_game.strings
		DataEditor.OBJECTDATA:
			new_dlg = preload("res://editors/object_data_editor.tscn").instantiate()
			new_dlg.strings = cur_game.get_strings()
			new_dlg.object_data = cur_game.object_data
		DataEditor.OBJECTCOMBINE:
			new_dlg = preload("res://editors/object_combine_editor.tscn").instantiate()
			new_dlg.strings = cur_game.get_strings()
			new_dlg.object_combine = cur_game.object_combine
		DataEditor.SHADER:
			new_dlg = preload("res://editors/shader_editor.tscn").instantiate()
			new_dlg.pmap = cur_game.light_palette_map
		DataEditor.UI:
			new_dlg = preload("res://editors/ui_editor.tscn").instantiate()
			new_dlg.gamedef = cur_game
		DataEditor.ABYSSMAL_OBJECTS:
			new_dlg = preload("res://editors/abyssmal_object_editor.tscn").instantiate()
			new_dlg.gamedef = cur_game
		DataEditor.ABYSSMAL_MOBS:
			new_dlg = preload("res://editors/abyssmal_mob_editor.tscn").instantiate()
			new_dlg.gamedef = cur_game
		DataEditor.ABYSSMAL_LEVELS:
			new_dlg = preload("res://editors/abyssmal_level_editor.tscn").instantiate()
			new_dlg.gamedef = cur_game
	if new_dlg:
		%PanelContainerEditor.add_child(new_dlg)

func _ready():
	build_game_list()
	# test
	if false and Settings.has("Ultima Underworld 1"):
		cur_game = games[0]
		cur_game.data_dir = Settings.read("Ultima Underworld 1")
		cur_game.load_binaries()
		%ButtonLoadData.visible = false
		%TabContainerMain.visible = true

func _on_option_button_game_item_selected(index: int) -> void:
	print("Selecting game index ", index)
	%TabContainerMain.visible = false
	%ButtonLoadData.visible = true
	set_editor(DataEditor.NONE)
	cur_game = games[index].duplicate()

func _on_button_load_data_pressed() -> void:
	var dlg = preload("res://ui/common/gamedataloader.tscn").instantiate()
	dlg.connect("data_loaded", func(success:bool):
		%ButtonLoadData.visible = !success
		%TabContainerMain.visible = success
		)
	var selected_idx:int = %OptionButtonGame.selected
	if selected_idx >= 0 and selected_idx < games.size():
		cur_game = games[selected_idx]
		dlg.gamedef = cur_game
	get_tree().current_scene.add_child(dlg)


func _on_button_edit_palettes_pressed() -> void:
	set_editor(DataEditor.PALETTES)

func _on_button_edit_bitmaps_pressed() -> void:
	set_editor(DataEditor.BITMAPS)

func _on_button_edit_graphics_pressed() -> void:
	set_editor(DataEditor.GRAPHICS)

func _on_button_edit_textures_pressed() -> void:
	set_editor(DataEditor.TEXTURES)

func _on_button_edit_fonts_pressed() -> void:
	set_editor(DataEditor.FONTS)
	
func _on_button_edit_critters_pressed() -> void:
	set_editor(DataEditor.CRITTERS)

func _on_button_edit_cutscenes_pressed() -> void:
	set_editor(DataEditor.CUTSCENES)

func _on_button_edit_weapons_pressed() -> void:
	set_editor(DataEditor.WEAPONS)

func _on_button_edit_levels_pressed() -> void:
	set_editor(DataEditor.LEVELS)

func _on_button_edit_strings_pressed() -> void:
	set_editor(DataEditor.STRINGS)

func _on_button_edit_object_data_pressed() -> void:
	set_editor(DataEditor.OBJECTDATA)

func _on_button_edit_object_combine_pressed() -> void:
	set_editor(DataEditor.OBJECTCOMBINE)

func _on_button_edit_shaders_pressed() -> void:
	set_editor(DataEditor.SHADER)

func _on_button_edit_ui_pressed() -> void:
	set_editor(DataEditor.UI)

func _on_button_edit_abyssmal_objects_pressed() -> void:
	set_editor(DataEditor.ABYSSMAL_OBJECTS)

func _on_button_edit_abyssmal_mobs_pressed() -> void:
	set_editor(DataEditor.ABYSSMAL_MOBS)

func _on_button_edit_abyssmal_levels_pressed() -> void:
	set_editor(DataEditor.ABYSSMAL_LEVELS)
