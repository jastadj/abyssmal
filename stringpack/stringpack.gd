class_name StringPack
extends RefCounted

# Game strings from STRINGS.PAK (see "data formats.txt" section 5).
# Huffman tree (u16 node count, 4 bytes per node: symbol, parent, left, right, last node is the root),
# then u16 block count and a directory of (u16 block number, u32 file offset).
# Each block: u16 string count, then u16 offsets relative to the end of the block header.
# Strings are huffman bit streams (msb first), terminated by '|'.

const END_OF_STRING:int = 0x7c # '|'
const LEAF:int = 0xff

var pack_name:String = ""
var blocks:Dictionary = {} # block number (int) -> PackedStringArray

func get_block_numbers() -> Array:
	var keys:Array = blocks.keys()
	keys.sort()
	return keys

func has_string(block:int, index:int) -> bool:
	return blocks.has(block) and index >= 0 and index < blocks[block].size()

func get_string(block:int, index:int) -> String:
	if !has_string(block, index): return ""
	return blocks[block][index]

func set_string(block:int, index:int, text:String) -> void:
	if !has_string(block, index): return
	var block_strings:PackedStringArray = blocks[block]
	block_strings[index] = text
	blocks[block] = block_strings

func get_string_count() -> int:
	var count:int = 0
	for block in blocks: count += blocks[block].size()
	return count

# on_progress (optional) is called as on_progress(blocks_done:int, block_total:int)
static func load_from_binary(filepath:String, on_progress:Callable = Callable()) -> StringPack:
	var data:PackedByteArray = FileAccess.get_file_as_bytes(filepath)
	if data.size() < 4:
		printerr("StringPack: unable to read ", filepath)
		return null
	
	# huffman tree
	var node_count:int = data.decode_u16(0)
	var pos:int = 2
	if node_count == 0 or pos + node_count * 4 + 2 > data.size():
		printerr("StringPack: invalid huffman tree in ", filepath)
		return null
	var symbols:PackedByteArray = data.slice(pos, pos + node_count * 4)
	pos += node_count * 4
	
	# block directory
	var block_count:int = data.decode_u16(pos)
	pos += 2
	if pos + block_count * 6 > data.size():
		printerr("StringPack: invalid block directory in ", filepath)
		return null
	
	var pack:StringPack = StringPack.new()
	pack.pack_name = filepath.get_file()
	for b in range(block_count):
		var block_number:int = data.decode_u16(pos + b * 6)
		var block_offset:int = data.decode_u32(pos + b * 6 + 2)
		if block_offset + 2 > data.size():
			printerr("StringPack: block ", block_number, " out of range in ", filepath)
			return null
		var string_count:int = data.decode_u16(block_offset)
		var strings_start:int = block_offset + 2 + string_count * 2
		var block_strings:PackedStringArray = PackedStringArray()
		block_strings.resize(string_count)
		for s in range(string_count):
			var string_offset:int = strings_start + data.decode_u16(block_offset + 2 + s * 2)
			block_strings[s] = _decode_string(data, string_offset, symbols, node_count)
		pack.blocks[block_number] = block_strings
		if on_progress.is_valid(): on_progress.call(b + 1, block_count)
	return pack

static func _decode_string(data:PackedByteArray, offset:int, nodes:PackedByteArray, node_count:int) -> String:
	var root:int = node_count - 1
	var chars:PackedByteArray = PackedByteArray()
	var byte_pos:int = offset
	var bit:int = 7
	var node:int = root
	while byte_pos < data.size():
		var right:bool = ((data[byte_pos] >> bit) & 1) == 1
		bit -= 1
		if bit < 0:
			bit = 7
			byte_pos += 1
		node = nodes[node * 4 + 3] if right else nodes[node * 4 + 2]
		if node >= node_count:
			printerr("StringPack: invalid huffman node at offset ", offset)
			break
		if nodes[node * 4 + 2] == LEAF:
			var symbol:int = nodes[node * 4]
			if symbol == END_OF_STRING: break
			chars.append(symbol)
			node = root
	# UW1 strings are plain 7-bit ascii (newlines included)
	return chars.get_string_from_ascii()
