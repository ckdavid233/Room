extends RefCounted
## Uncompressed, single-part FLOAT scanlines use the OpenEXR v2 layout.
## This writer also works in export templates built without editor image codecs.
const MAGIC:=20000630

static func string0(s:String) -> PackedByteArray:
	var out:=s.to_ascii_buffer()
	out.append(0)
	return out

static func attr(s:String,kind:String,payload:PackedByteArray) -> PackedByteArray:
	var res:=string0(s)
	res.append_array(string0(kind))
	res.append_array(PackedInt32Array([payload.size()]).to_byte_array())
	res.append_array(payload)
	return res

static func write(file:String,dim:Vector2i,bytes:PackedByteArray,n:int,rec:Dictionary) -> Error:
	if dim.x<1 or dim.y<1 or bytes.size()!=dim.x*dim.y*12 or n<1:return ERR_INVALID_DATA
	var channels:=PackedByteArray()
	for ch in ["B","G","R"]:
		channels.append_array(string0(ch))
		channels.append_array(PackedInt32Array([2,0,1,1]).to_byte_array())
	channels.append(0)
	var header:=PackedInt32Array([MAGIC,2]).to_byte_array()
	header.append_array(attr("channels","chlist",channels))
	header.append_array(attr("compression","compression",PackedByteArray([0])))
	for tag in ["dataWindow","displayWindow"]:
		header.append_array(attr(tag,"box2i",PackedInt32Array([0,0,dim.x-1,dim.y-1]).to_byte_array()))
	header.append_array(attr("lineOrder","lineOrder",PackedByteArray([0])))
	header.append_array(attr("pixelAspectRatio","float",PackedFloat32Array([1.]).to_byte_array()))
	header.append_array(attr("screenWindowCenter","v2f",PackedFloat32Array([0.,0.]).to_byte_array()))
	header.append_array(attr("screenWindowWidth","float",PackedFloat32Array([1.]).to_byte_array()))
	header.append_array(attr("chromaticities","chromaticities",PackedFloat32Array([.64,.33,.30,.60,.15,.06,.3127,.3290]).to_byte_array()))
	header.append_array(attr("comments","string","Afterlight Field 35 | Linear RGB / D65 | pre-tonemap".to_ascii_buffer()))
	header.append_array(attr("afterlightSamples","int",PackedInt32Array([n]).to_byte_array()))
	header.append_array(attr("focus","float",PackedFloat32Array([float(rec.get("distance",0))]).to_byte_array()))
	header.append_array(attr("aperture","float",PackedFloat32Array([float(rec.get("aperture",0))]).to_byte_array()))
	header.append(0)
	var f:=FileAccess.open(file+".part",FileAccess.WRITE)
	if not f:return FileAccess.get_open_error()
	f.store_buffer(header)
	var row:=dim.x*12
	var origin:=header.size()+8*dim.y
	for y in dim.y:f.store_64(origin+y*(row+8))
	for y in dim.y:
		f.store_32(y)
		f.store_32(row)
		f.store_buffer(bytes.slice(y*row,(y+1)*row))
	var ok:=f.get_error()
	f.close()
	if ok==OK:ok=DirAccess.rename_absolute(ProjectSettings.globalize_path(file+".part"),ProjectSettings.globalize_path(file))
	if ok!=OK and FileAccess.file_exists(file+".part"):DirAccess.remove_absolute(ProjectSettings.globalize_path(file+".part"))
	return ok

static func load_plate(file:String,dim:Vector2i) -> Texture2D:
	# This path reads the room's own fixed-width scanlines. Other EXR producers
	# can use arbitrary channels, compression and chunk ordering.
	if dim.x<1 or dim.y<1 or dim.x>3840 or dim.y>3840:return null
	var f:=FileAccess.open(file,FileAccess.READ)
	if not f or f.get_32()!=MAGIC or f.get_32()!=2:return null
	var row:=dim.x*12
	var base:=f.get_length()-(8+row)*dim.y
	if base<8+dim.y*8:return null
	f.seek(base)
	var output:=StreamPeerBuffer.new()
	for y in dim.y:
		if f.get_32()!=y or f.get_32()!=row:return null
		var chunk:=f.get_buffer(row)
		if chunk.size()!=row:return null
		output.put_data(chunk)
	var buffer:=Image.create_from_data(dim.x*3,dim.y,false,Image.FORMAT_RF,output.data_array)
	return ImageTexture.create_from_image(buffer)
