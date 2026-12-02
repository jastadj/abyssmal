shader_type canvas_item;

// Cutscene frames store a palette index in the red channel.
// Each cutscene animation has its own 256 color palette (256 x 1 texture), no color rotation.
uniform sampler2D palette_texture : filter_nearest;

void fragment()
{
	int idx = int(texture(TEXTURE, UV).r * 255.0 + 0.5);
	COLOR = texelFetch(palette_texture, ivec2(idx, 0), 0);
}
