extends PanelContainer

# Weapon animation viewer.
# Pick a weapon, hand, attack and skin color, then play or step through the frames.
# Frames are drawn at their WEAPONS.DAT coordinates inside an outline of the 3D view
# (176x112), whose lower left corner sits at the world origin.

const DEFAULT_FPS:float = 8.0
const ATTACK_ALL:int = WeaponAnim.ATTACK_COUNT + 1 # every frame of the weapon (0..27)

var palette:Palette = null

var weaponanim:WeaponAnim = null:
	get(): return weaponanim
	set(val):
		weaponanim = val
		if is_inside_tree():
			_build_lists()

var weapon_index:int = 0
var hand_index:int = 0
var attack_index:int = 0
var skin_index:int = 0
var frame_index:int = 0

var playing:bool = true
var fps:float = DEFAULT_FPS
var _frame_time:float = 0.0
var _frames:Array[int] = [] # frame numbers (0..27) of the current attack

func _ready():
	%Sprite2D.texture_filter = TEXTURE_FILTER_NEAREST
	%Sprite2D.centered = false
	%SpinBoxFPS.value = fps
	var view:Vector2 = Vector2(WeaponAnim.VIEW_SIZE)
	%ColorRectView.position = Vector2(0, -view.y)
	%ColorRectView.size = view
	%Line2DView.points = PackedVector2Array([Vector2(0, 0), Vector2(view.x, 0), Vector2(view.x, -view.y), Vector2(0, -view.y), Vector2(0, 0)])
	%Camera2D.position = Vector2(view.x / 2.0, -view.y / 2.0)
	_update_play_button()
	weaponanim = weaponanim

func _process(delta:float):
	if !playing or fps <= 0.0: return
	if _frames.size() <= 1: return
	_frame_time += delta
	var step:float = 1.0 / fps
	while _frame_time >= step:
		_frame_time -= step
		_set_frame((frame_index + 1) % _frames.size())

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

func _build_lists():
	%OptionButtonWeapon.clear()
	for n in WeaponAnim.WEAPON_NAMES: %OptionButtonWeapon.add_item(n)
	%OptionButtonHand.clear()
	for n in WeaponAnim.HAND_NAMES: %OptionButtonHand.add_item(n)
	%OptionButtonAttack.clear()
	for n in WeaponAnim.ATTACK_NAMES: %OptionButtonAttack.add_item(n)
	%OptionButtonAttack.add_item("Ready")
	%OptionButtonAttack.add_item("All frames")
	%OptionButtonSkin.clear()
	if weaponanim and weaponanim.aux_palette:
		for i in range(weaponanim.aux_palette.aux_palettes.size()):
			%OptionButtonSkin.add_item(str(i))
	%OptionButtonWeapon.select(clampi(weapon_index, 0, %OptionButtonWeapon.item_count - 1))
	%OptionButtonHand.select(clampi(hand_index, 0, %OptionButtonHand.item_count - 1))
	_select_skin(skin_index)
	_select_attack(attack_index)

func _select_weapon(index:int):
	weapon_index = clampi(index, 0, WeaponAnim.WEAPON_COUNT - 1)
	_restart()

func _select_hand(index:int):
	hand_index = clampi(index, 0, WeaponAnim.HAND_COUNT - 1)
	_restart()

func _select_attack(index:int):
	attack_index = clampi(index, 0, ATTACK_ALL)
	%OptionButtonAttack.select(attack_index)
	_frames.clear()
	if attack_index == ATTACK_ALL:
		for f in range(WeaponAnim.FRAMES_PER_WEAPON): _frames.append(f)
	else:
		_frames = WeaponAnim.attack_frames(attack_index)
	_restart()

func _select_skin(index:int):
	skin_index = maxi(index, 0)
	if %OptionButtonSkin.item_count > 0:
		skin_index = mini(skin_index, %OptionButtonSkin.item_count - 1)
		%OptionButtonSkin.select(skin_index)
	_update_sprite()

func _restart():
	_frame_time = 0.0
	_set_frame(0)

#endregion

#region frames

func _set_frame(index:int):
	if _frames.is_empty(): frame_index = 0
	else: frame_index = posmod(index, _frames.size())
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
	if weaponanim == null or weaponanim.frames.is_empty() or palette == null or _frames.is_empty():
		%Sprite2D.texture = null
		%LabelInfo.text = "No weapon animations loaded"
		return
	var frame:int = _frames[frame_index]
	var img:IndexedImage = weaponanim.get_frame(hand_index, weapon_index, frame)
	var pos:Vector2i = weaponanim.get_position(hand_index, weapon_index, frame)
	var blank:bool = WeaponAnim.is_blank(img)
	%Sprite2D.visible = !blank
	%Sprite2D.texture = null if blank else img.texture
	# coordinates are the upper left corner relative to the 3D view's lower left (y up)
	%Sprite2D.position = Vector2(pos.x, -pos.y)
	var mat:ShaderMaterial = %Sprite2D.material
	mat.set_shader_parameter("palette_texture", palette.texture)
	mat.set_shader_parameter("palette_index", 0)
	mat.set_shader_parameter("has_mapper", false)
	var has_aux:bool = weaponanim.aux_palette != null and skin_index < weaponanim.aux_palette.aux_palettes.size()
	mat.set_shader_parameter("has_aux_palette", has_aux)
	if has_aux:
		mat.set_shader_parameter("aux_palette_texture", weaponanim.aux_palette.texture)
		mat.set_shader_parameter("aux_palette", skin_index)
	# describe the frame
	var phase:String = "ready"
	if frame < WeaponAnim.READY_FRAME:
		phase = "%s %s %d" % [
			WeaponAnim.ATTACK_NAMES[frame / WeaponAnim.FRAMES_PER_ATTACK],
			"power-up" if frame % WeaponAnim.FRAMES_PER_ATTACK < WeaponAnim.POWERUP_FRAMES else "attack",
			frame % WeaponAnim.FRAMES_PER_ATTACK]
	var dims:Vector2i = img.dims if img else Vector2i()
	%LabelInfo.text = "Frame %d/%d  (%s, GR index %d)  %dx%d  at %d,%d%s" % [
		frame_index + 1, _frames.size(), phase,
		WeaponAnim.frame_index(hand_index, weapon_index, frame),
		dims.x, dims.y, pos.x, pos.y, "  (blank)" if blank else ""]

#endregion

#region signals

func _on_option_button_weapon_item_selected(index:int) -> void:
	_select_weapon(index)

func _on_option_button_hand_item_selected(index:int) -> void:
	_select_hand(index)

func _on_option_button_attack_item_selected(index:int) -> void:
	_select_attack(index)

func _on_option_button_skin_item_selected(index:int) -> void:
	_select_skin(index)

func _on_spin_box_fps_value_changed(value:float) -> void:
	fps = value

func _on_button_left_pressed() -> void:
	_step(-1)

func _on_button_play_pressed() -> void:
	_toggle_play()

func _on_button_right_pressed() -> void:
	_step(1)

#endregion
