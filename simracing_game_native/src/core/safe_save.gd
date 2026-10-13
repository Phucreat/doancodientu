extends RefCounted
## Keep a validated previous generation; recover it if the primary is corrupt.
static func read_valid(path: String, validator: Callable) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return null
	return json.data if json.data is Dictionary and validator.call(json.data) else null

static func load_data(path: String, defaults: Dictionary, validator: Callable) -> Dictionary:
	for candidate in [path, path + ".bak"]:
		var data: Variant = read_valid(candidate, validator)
		if data != null:
			return {"data": data, "recovered": candidate != path, "error": ""}
	var damaged := FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")
	return {"data": defaults.duplicate(true), "recovered": false,
		"error": "Dữ liệu lưu bị lỗi; đang dùng mặc định." if damaged else ""}

static func write_data(path: String, data: Dictionary, validator: Callable) -> Error:
	if not validator.call(data):
		return ERR_INVALID_DATA
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	if read_valid(temporary, validator) == null:
		return ERR_FILE_CORRUPT
	# Never replace a healthy backup with an invalid primary.
	if read_valid(path, validator) != null:
		error = DirAccess.copy_absolute(path, path + ".bak.tmp")
		if error != OK:
			return error
		error = DirAccess.rename_absolute(path + ".bak.tmp", path + ".bak")
		if error != OK:
			return error
	return DirAccess.rename_absolute(temporary, path)

static func number(value: Variant, minimum: float, maximum: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= minimum and float(value) <= maximum
