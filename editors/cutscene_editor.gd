extends PanelContainer

# Cutscene viewer.
# Browse the cutscenes (CUTS/CSxxx.Nyy), pick one of its animations, then play or step through the frames.
# Each animation is drawn with its own palette. CSxxx.N00 control files are only listed (format undocumented).

const DEFAULT_FPS:float = 6.0

# from "data formats.txt" 2.2.1 (* = not in "static" install)
const ANIM_DESCRIPTIONS:Dictionary = {
	"CS000.N01": "black screen",
	"CS000.N02": "garamon in swirling air",
	"CS000.N03": "garamon talking",
	"CS000.N04": "garamon talking",
	"CS000.N05": "garamon talking",
	"CS000.N06": "garamon in swirling air",
	"CS000.N07": "garamon appearing",
	"CS000.N10": "intro w/ tyball stealing princess, troll and guards etc.",
	"CS000.N11": "almric talking, on throne",
	"CS000.N12": "almric talking, closeup",
	"CS000.N15": "guard talking",
	"CS000.N16": "guard talking",
	"CS000.N17": "guard talking",
	"CS000.N20": "mountain scene, avatar taken to the abyss",
	"CS000.N21": "mountain scene",
	"CS000.N22": "abyss doors closed, from outside",
	"CS000.N23": "doors closed, from inside, w/ avatar",
	"CS000.N24": "guard talking, with purple background",
	"CS000.N25": "guard talking, with purple background",
	"CS001.N01": "ship approaching, abyss collapsing",
	"CS001.N02": "ship taking avatar on board",
	"CS001.N03": "almric talking, on ship",
	"CS001.N04": "almric talking, on ship",
	"CS001.N05": "almric talking, on ship, birds in background",
	"CS001.N06": "arial talking",
	"CS001.N07": "arial talking",
	"CS001.N10": "abyss collapsing, ship sails away",
	"CS002.N01": "dying tyball talking",
	"CS002.N02": "dying tyball talking",
	"CS002.N03": "dying tyball talking",
	"CS002.N04": "dying tyball, dying",
	"CS003.N01": "arial talking",
	"CS003.N02": "arial talking",
	"CS011.N01": "splash screen",
	"CS012.N01": "acknowledgements",
	"CS013.N01": "goblet with letters \"in\"",
	"CS014.N01": "goblet with letters \"sa\"",
	"CS015.N01": "goblet with letters \"hn\"",
	"CS400.N01": "\"look\" graphics for windows to abyss volcano core",
	"CS401.N01": "grave stones",
	"CS402.N01": "death skulls w/ silver sapling",
	"CS403.N01": "death skulls animation",
	"CS403.N02": "death skull end anim",
	"CS404.N01": "anvil graphics",
	"CS410.N01": "map piece showing some traps",
}

var cutscenes:Array[Cutscene] = []:
	get(): return cutscenes
	set(val):
		cutscenes = val
		if is_inside_tree():
			_build_cutscene_list()

var cutscene_index:int = 0
var anim_index:int = 0
var frame_index:int = 0

var playing:bool = true
var fps:float = DEFAULT_FPS
var _frame_time:float = 0.0

func _ready():
	%Sprite2D.texture_filter = TEXTURE_FILTER_NEAREST
	%Sprite2D.centered = false
	%SpinBoxFPS.value = fps
	_update_play_button()
	cutscenes = cutscenes

func _process(delta:float):
	if !playing or fps <= 0.0: return
	var anim:Cutscene.Anim = _current_anim()
	if anim == null or anim.frames.size() <= 1: return
	_frame_time += delta
	var step:float = 1.0 / fps
	while _frame_time >= step:
		_frame_time -= step
		_set_frame((frame_index + 1) % anim.frames.size())

func _input(event):
	if event is InputEventKey and event.pressed and !event.echo:
		match event.keycode:
			KEY_LEFT:
				_step(-1)
				get_viewport().set_input_as_handled()
			KEY_RIGHT:
				_step(1)
				get_viewport().set_input_as_handled()
			KEY_SPACE:
				_toggle_play()
				get_viewport().set_input_as_handled()

#region building lists

func _build_cutscene_list():
	%OptionButtonCutscene.clear()
	for cutscene in cutscenes:
		var label:String = cutscene.cutscene_name
		if cutscene.anims.is_empty(): label += " (control file only)"
		else: label += " [%d anims]" % cutscene.anims.size()
		%OptionButtonCutscene.add_item(label)
	_select_cutscene(0)

func _select_cutscene(index:int):
	cutscene_index = clampi(index, 0, maxi(cutscenes.size() - 1, 0))
	if !cutscenes.is_empty():
		%OptionButtonCutscene.select(cutscene_index)
	_build_anim_list()

func _build_anim_list():
	%OptionButtonAnim.clear()
	var cutscene:Cutscene = _current_cutscene()
	if cutscene:
		for anim in cutscene.anims:
			var label:String = anim.file_name.get_extension()
			var key:String = anim.file_name.to_upper()
			if ANIM_DESCRIPTIONS.has(key): label += " " + ANIM_DESCRIPTIONS[key]
			label += " [%d]" % anim.frames.size()
			%OptionButtonAnim.add_item(label)
	%OptionButtonAnim.disabled = %OptionButtonAnim.item_count == 0
	_select_anim(0)

func _select_anim(index:int):
	anim_index = 0
	var cutscene:Cutscene = _current_cutscene()
	if cutscene and !cutscene.anims.is_empty():
		anim_index = clampi(index, 0, cutscene.anims.size() - 1)
		%OptionButtonAnim.select(anim_index)
	# start at the animation's own frame rate
	var anim:Cutscene.Anim = _current_anim()
	if anim and anim.fps > 0:
		fps = anim.fps
		%SpinBoxFPS.set_value_no_signal(fps)
	_frame_time = 0.0
	_set_frame(0)

#endregion

#region frames

func _current_cutscene() -> Cutscene:
	if cutscene_index < 0 or cutscene_index >= cutscenes.size(): return null
	return cutscenes[cutscene_index]

func _current_anim() -> Cutscene.Anim:
	var cutscene:Cutscene = _current_cutscene()
	if cutscene == null or anim_index < 0 or anim_index >= cutscene.anims.size(): return null
	return cutscene.anims[anim_index]

func _set_frame(index:int):
	var anim:Cutscene.Anim = _current_anim()
	if anim == null or anim.frames.is_empty():
		frame_index = 0
	else:
		frame_index = posmod(index, anim.frames.size())
	_update_sprite()

func _step(dir:int):
	playing = false
	_update_play_button()
	_set_frame(frame_index + dir)

func _toggle_play():
	playing = !playing
	_frame_time = 0.0
	_update_play_button()

func _update_play_button():
	%ButtonPlay.text = "||" if playing else ">"

func _update_sprite():
	if !is_inside_tree(): return
	var cutscene:Cutscene = _current_cutscene()
	var anim:Cutscene.Anim = _current_anim()
	if anim == null or anim.frames.is_empty():
		%Sprite2D.texture = null
		if cutscene == null:
			%LabelInfo.text = "No cutscenes loaded"
		else:
			%LabelInfo.text = "%s has no animations, control file %s (%d bytes)" % [
				cutscene.cutscene_name, cutscene.control_file.get_file(), cutscene.control_data.size()]
		return
	%Sprite2D.texture = anim.get_frame_texture(frame_index)
	var mat:ShaderMaterial = %Sprite2D.material
	mat.set_shader_parameter("palette_texture", anim.palette_texture)
	%LabelInfo.text = "%s  frame %d/%d  %dx%d  %d fps" % [
		anim.file_name, frame_index + 1, anim.frames.size(), anim.width, anim.height, anim.fps]

#endregion

#region signals

func _on_option_button_cutscene_item_selected(index:int) -> void:
	_select_cutscene(index)

func _on_option_button_anim_item_selected(index:int) -> void:
	_select_anim(index)

func _on_spin_box_fps_value_changed(value:float) -> void:
	fps = value

func _on_button_left_pressed() -> void:
	_step(-1)

func _on_button_play_pressed() -> void:
	_toggle_play()

func _on_button_right_pressed() -> void:
	_step(1)

#endregion
