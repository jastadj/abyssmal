extends PanelContainer

# Critter animation viewer.
# Browse the critter animations (CRxxPAGE.Nyy), pick an anim slot and an aux palette,
# then play or step through the frames. Frames are pinned at their hotspot (world origin).

const SPRITE_SCALE:float = 2.0
const DEFAULT_FPS:float = 8.0

const SLOT_NAMES:Dictionary = {
	0x00: "combat idle",
	0x01: "attack, bash",
	0x02: "attack, slash",
	0x03: "attack, thrust",
	0x05: "second weapon attack",
	0x07: "walking towards player",
	0x0c: "death",
	0x0d: "unknown (0d)",
	0x20: "idle, 180 deg (away)",
	0x21: "idle, 135 deg",
	0x22: "idle, 90 deg",
	0x23: "idle, 45 deg",
	0x24: "idle, 0 deg (towards)",
	0x25: "idle, -45 deg",
	0x26: "idle, -90 deg",
	0x27: "idle, -135 deg",
	0x80: "walking, 180 deg (away)",
	0x81: "walking, 135 deg",
	0x82: "walking, 90 deg",
	0x83: "walking, 45 deg",
	0x84: "walking, 0 deg (towards)",
	0x85: "walking, -45 deg",
	0x86: "walking, -90 deg",
	0x87: "walking, -135 deg",
}

var palette:Palette = null

var critteranim:CritterAnim = null:
	get(): return critteranim
	set(val):
		critteranim = val
		if is_inside_tree():
			_build_critter_list()

# one entry per critter animation that has pages: {anim_index, name, pages:Array}
var _critters:Array = []
# one entry per usable slot of the selected critter: {slot, page:CritterAnim.Anim, frames:Array[int]}
var _slots:Array = []

var critter_index:int = 0
var slot_index:int = 0
var auxpal_index:int = 0
var frame_index:int = 0

var playing:bool = true
var fps:float = DEFAULT_FPS
var _frame_time:float = 0.0

func _ready():
	%Sprite2D.texture_filter = TEXTURE_FILTER_NEAREST
	%Sprite2D.scale = Vector2(1,1) * SPRITE_SCALE
	%Sprite2D.centered = false
	%SpinBoxFPS.value = fps
	_update_play_button()
	critteranim = critteranim

func _process(delta:float):
	if !playing or fps <= 0.0: return
	var frames:Array = _current_frames()
	if frames.size() <= 1: return
	_frame_time += delta
	var step:float = 1.0 / fps
	while _frame_time >= step:
		_frame_time -= step
		_set_frame((frame_index + 1) % frames.size())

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

func _build_critter_list():
	_critters.clear()
	%OptionButtonCritter.clear()
	if critteranim:
		var by_index:Dictionary = {}
		for page:CritterAnim.Anim in critteranim.anims:
			if page == null: continue
			if !by_index.has(page.anim_index):
				var aname:String = ""
				if page.anim_index >= 0 and page.anim_index < critteranim.animinfos.size():
					aname = critteranim.animinfos[page.anim_index].name
				by_index[page.anim_index] = {"anim_index": page.anim_index, "name": aname, "pages": []}
			by_index[page.anim_index]["pages"].append(page)
		var keys:Array = by_index.keys()
		keys.sort()
		for k in keys:
			by_index[k]["pages"].sort_custom(func(a, b): return a.page < b.page)
			_critters.append(by_index[k])
	for c in _critters:
		%OptionButtonCritter.add_item("%02o %s" % [c["anim_index"], c["name"]])
	_select_critter(0)

func _select_critter(index:int):
	critter_index = clampi(index, 0, maxi(_critters.size() - 1, 0))
	if !_critters.is_empty():
		%OptionButtonCritter.select(critter_index)
	_build_auxpal_list()
	_build_slot_list()

func _build_auxpal_list():
	%OptionButtonAuxPalette.clear()
	var page:CritterAnim.Anim = _first_page()
	if page == null:
		_select_auxpal(0)
		return
	var anim_index:int = _critters[critter_index]["anim_index"]
	for p in range(page.aux_pals.size()):
		# list the NPC object ids (0x40 + npc type) that use this anim/aux pal combination
		var npcs:PackedStringArray = []
		for i in range(critteranim.npcinfos.size()):
			var info:CritterAnim.NPCInfo = critteranim.npcinfos[i]
			if info.anim == anim_index and info.auxpal == p:
				npcs.append("%03x" % (0x40 + i))
		var label:String = str(p)
		if !npcs.is_empty(): label += " (NPC " + ", ".join(npcs) + ")"
		%OptionButtonAuxPalette.add_item(label)
	_select_auxpal(0)

func _select_auxpal(index:int):
	auxpal_index = maxi(index, 0)
	if %OptionButtonAuxPalette.item_count > 0:
		auxpal_index = mini(auxpal_index, %OptionButtonAuxPalette.item_count - 1)
		%OptionButtonAuxPalette.select(auxpal_index)
	_update_sprite()

func _build_slot_list():
	_slots.clear()
	%OptionButtonSlot.clear()
	if !_critters.is_empty():
		for page:CritterAnim.Anim in _critters[critter_index]["pages"]:
			for i in range(page.segments.size()):
				var seg:CritterAnim.Anim.AnimSegment = page.segments[i]
				if seg == null: continue
				# keep only frame indices that exist in this page
				var frames:Array[int] = []
				for fi in seg.frame_indices:
					if fi >= 0 and fi < page.frames.size() and page.frames[fi] != null:
						frames.append(fi)
				if frames.is_empty(): continue
				_slots.append({"slot": page.base_slot + i, "page": page, "frames": frames})
		_slots.sort_custom(func(a, b): return a["slot"] < b["slot"])
	for s in _slots:
		var slot:int = s["slot"]
		var label:String = "%02x" % slot
		if SLOT_NAMES.has(slot): label += " " + SLOT_NAMES[slot]
		label += " [%d]" % s["frames"].size()
		%OptionButtonSlot.add_item(label)
	_select_slot(0)

func _select_slot(index:int):
	slot_index = clampi(index, 0, maxi(_slots.size() - 1, 0))
	if !_slots.is_empty():
		%OptionButtonSlot.select(slot_index)
	_frame_time = 0.0
	_set_frame(0)

#endregion

#region frames

func _first_page() -> CritterAnim.Anim:
	if _critters.is_empty(): return null
	var pages:Array = _critters[critter_index]["pages"]
	if pages.is_empty(): return null
	return pages[0]

func _current_frames() -> Array:
	if _slots.is_empty(): return []
	return _slots[slot_index]["frames"]

func _set_frame(index:int):
	var frames:Array = _current_frames()
	if frames.is_empty():
		frame_index = 0
	else:
		frame_index = posmod(index, frames.size())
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
	var frames:Array = _current_frames()
	if frames.is_empty() or palette == null:
		%Sprite2D.texture = null
		%LabelInfo.text = "No frames" if _critters.size() > 0 else "No critter animations loaded"
		return
	var slot:Dictionary = _slots[slot_index]
	var page:CritterAnim.Anim = slot["page"]
	var img:IndexedImage = page.frames[frames[frame_index]]
	%Sprite2D.texture = img.texture
	# pin the hotspot at the world origin
	%Sprite2D.offset = -Vector2(img.hotspot)
	var mat:ShaderMaterial = %Sprite2D.material
	mat.set_shader_parameter("palette_texture", palette.texture)
	mat.set_shader_parameter("palette_index", 0)
	mat.set_shader_parameter("has_mapper", false)
	# critter aux palettes are 32 entries stored in each page
	var has_aux:bool = page.aux_pal_texture != null and auxpal_index < page.aux_pals.size()
	mat.set_shader_parameter("has_aux_palette", has_aux)
	if has_aux:
		mat.set_shader_parameter("aux_palette_texture", page.aux_pal_texture)
		mat.set_shader_parameter("aux_palette", auxpal_index)
	%LabelInfo.text = "Frame %d/%d  (page %s frame %d)  %dx%d  hotspot %d,%d" % [
		frame_index + 1, frames.size(), page.file_name, frames[frame_index],
		img.dims.x, img.dims.y, img.hotspot.x, img.hotspot.y]

#endregion

#region signals

func _on_option_button_critter_item_selected(index:int) -> void:
	_select_critter(index)

func _on_option_button_slot_item_selected(index:int) -> void:
	_select_slot(index)

func _on_option_button_aux_palette_item_selected(index:int) -> void:
	_select_auxpal(index)

func _on_spin_box_fps_value_changed(value:float) -> void:
	fps = value

func _on_button_left_pressed() -> void:
	_step(-1)

func _on_button_play_pressed() -> void:
	_toggle_play()

func _on_button_right_pressed() -> void:
	_step(1)

#endregion
