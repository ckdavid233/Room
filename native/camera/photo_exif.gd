extends RefCounted
## Minimal TIFF/Exif writer. Photography files remain usable outside the game.
## All IFD offsets are relative to the eight-byte TIFF header after "Exif\0\0".
static func scalar(value:int,bytes:int) -> PackedByteArray:
	var data:=PackedByteArray()
	data.resize(bytes)
	if bytes==2:data.encode_u16(0,value)
	else:data.encode_u32(0,value)
	return data

static func rational(n:int,d:int,signed:=false) -> PackedByteArray:
	var data:=PackedByteArray()
	data.resize(8)
	if signed:
		data.encode_s32(0,n)
		data.encode_s32(4,d)
	else:
		data.encode_u32(0,maxi(0,n))
		data.encode_u32(4,d)
	return data

static func ascii_tag(id:int,txt:String) -> Array:
	var value:=txt.to_ascii_buffer()
	value.append(0)
	return [id,2,value.size(),value]

static func table(rows:Array,offset:int) -> PackedByteArray:
	rows.sort_custom(func(a,b):return a[0]<b[0])
	var data:=PackedByteArray()
	data.resize(2+rows.size()*12+4)
	data.encode_u16(0,rows.size())
	var extra:=PackedByteArray()
	for i in rows.size():
		var row:Array=rows[i]
		var p:=2+i*12
		data.encode_u16(p,row[0])
		data.encode_u16(p+2,row[1])
		data.encode_u32(p+4,row[2])
		var value:PackedByteArray=row[3]
		if value.size()<=4:
			for j in value.size():data[p+8+j]=value[j]
		else:
			data.encode_u32(p+8,offset+data.size()+extra.size())
			extra.append_array(value)
			if extra.size()%2:extra.append(0)
	data.append_array(extra)
	return data

static func bytes_for(meta:Dictionary) -> PackedByteArray:
	var stamp:Dictionary=Time.get_datetime_dict_from_system()
	var local_time:="%04d:%02d:%02d %02d:%02d:%02d"%[stamp.year,stamp.month,stamp.day,stamp.hour,stamp.minute,stamp.second]
	var exposed_at:=str(meta.get("captured","")).replace("-",
		":").replace("T"," ")
	if exposed_at.length()!=19:exposed_at=local_time
	var primary: Array=[
		ascii_tag(0x010e,meta.description),
		ascii_tag(0x010f,"Afterlight Optical Works"),ascii_tag(0x0110,"Field 35"),
		[0x0112,3,1,scalar(1,2)],ascii_tag(0x0131,"Afterlight "+str(ProjectSettings.get_setting("application/config/version"))),
		ascii_tag(0x0132,local_time),[0x8769,4,1,scalar(0,4)]]
	var sub_offset:=8+table(primary,8).size()
	for row in primary:
		if row[0]==0x8769:row[3]=scalar(sub_offset,4)
	var sub:Array=[
		[0x9000,7,4,"0232".to_ascii_buffer()],ascii_tag(0x9003,exposed_at),
		[0x9204,10,1,rational(roundi(meta.ev*3.),3,true)],
		[0x9206,5,1,rational(roundi(meta.distance*1000.),1000)],
		[0x920a,5,1,rational(roundi(meta.mm*10.),10)],
		[0xa001,3,1,scalar(1,2)],[0xa002,4,1,scalar(meta.width,4)],[0xa003,4,1,scalar(meta.height,4)],
		ascii_tag(0xa434,"Field 35 variable focal length")]
	if meta.aperture>0.:sub.append([0x829d,5,1,rational(roundi(meta.aperture*10.),10)])
	if meta.has("iso"):sub.append([0x8827,3,1,scalar(int(meta.iso),2)])
	var data:=PackedByteArray([69,120,105,102,0,0,73,73,42,0,8,0,0,0])
	data.append_array(table(primary,8))
	data.append_array(table(sub,sub_offset))
	return data

static func write_jpeg(image:Image,destination:String,meta:Dictionary) -> Error:
	var jpg:=image.save_jpg_to_buffer(.94)
	if jpg.size()<4:return ERR_INVALID_DATA
	var exif:=bytes_for(meta)
	var length:=exif.size()+2
	var tmp:=destination+".part"
	var output:=FileAccess.open(tmp,FileAccess.WRITE)
	if not output:return FileAccess.get_open_error()
	output.store_buffer(PackedByteArray([255,216,255,225,(length>>8)&255,length&255]))
	output.store_buffer(exif)
	output.store_buffer(jpg.slice(2))
	var status:=output.get_error()
	output.close()
	if status==OK:status=DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(destination))
	if status!=OK and FileAccess.file_exists(tmp):DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	return status
