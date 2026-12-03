class_name IndexedImagePreview
extends RefCounted

# Turns an IndexedImage into a plain RGBA texture on the CPU (no palette shader needed), for icons
# and previews in editors. 4-bit images go through their aux palette first.

static func make_texture(img:IndexedImage, palette:Palette, aux:AuxPalette, palette_index:int = 0) -> ImageTexture:
	if img == null or palette == null or img.dims.x <= 0 or img.dims.y <= 0: return null
	if palette_index < 0 or palette_index >= palette.palettes.size(): return null
	var colors:Array = palette.palettes[palette_index]
	var aux_map:Array = []
	if img.uses_auxpalette() and aux and img.aux_palette < aux.aux_palettes.size():
		aux_map = aux.aux_palettes[img.aux_palette]
	var width:int = img.dims.x
	var out:Image = Image.create(width, img.dims.y, false, Image.FORMAT_RGBA8)
	var count:int = mini(img.data.size(), width * img.dims.y)
	for i in range(count):
		var index:int = img.data[i]
		if !aux_map.is_empty(): index = aux_map[index] if index < aux_map.size() else 0
		if index < 0 or index >= colors.size(): continue
		out.set_pixel(i % width, i / width, colors[index])
	return ImageTexture.create_from_image(out)
