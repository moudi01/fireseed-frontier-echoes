extends Node

signal textures_changed

# Bundled textures use Godot's import/remap system. Loose images beside the EXE
# have no import metadata: decode on a worker and upload on the render thread.
var external_root := OS.get_executable_path().get_base_dir().path_join("cutscenes")
var textures := {}
var _resources := {}
var _workers := {}
var _decoded := {}
var _lock := Mutex.new()
var _retired := false
var threaded_requests := 0


func candidates(id: String, slot: String, fallback := "") -> PackedStringArray:
	var paths := PackedStringArray()
	var local_slot := slot.replace("\\", "/")
	if not local_slot.is_empty() and local_slot.is_relative_path() and not ".." in local_slot.split("/"):
		var relative := id.path_join(local_slot)
		var loose := external_root.path_join(relative)
		if FileAccess.file_exists(loose):
			paths.append(loose)
		var packed := "res://assets/cutscenes/".path_join(relative)
		if ResourceLoader.exists(packed, "Texture2D"):
			paths.append(packed)
	if not fallback.is_empty() and ResourceLoader.exists(fallback, "Texture2D"):
		paths.append(fallback)
	return paths


func request(paths: PackedStringArray, synchronous := false) -> void:
	for path in paths:
		if textures.has(path) or _resources.has(path) or _workers.has(path):
			continue
		if path.begins_with("res://"):
			if not synchronous and ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
				threaded_requests += 1
				_resources[path] = true
			elif synchronous or DisplayServer.get_name() == "headless":
				textures[path] = load(path)
		elif synchronous:
			_decode(path)
			_collect_image(path)
		else:
			_workers[path] = WorkerThreadPool.add_task(_decode.bind(path))
	set_process(not _resources.is_empty() or not _workers.is_empty())


func _decode(path: String) -> void:
	var image := Image.load_from_file(path)
	_lock.lock()
	_decoded[path] = image
	_lock.unlock()


func _collect_image(path: String) -> void:
	_lock.lock()
	var image: Image = _decoded[path]
	_decoded.erase(path)
	_lock.unlock()
	if not _retired and image != null and not image.is_empty():
		textures[path] = ImageTexture.create_from_image(image)


func first(paths: PackedStringArray, fallback: Texture2D = null) -> Texture2D:
	for path in paths:
		if textures.get(path) != null:
			return textures[path]
	return fallback


func _process(_delta: float) -> void:
	var count := textures.size()
	for path: String in _resources.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				textures[path] = ResourceLoader.load_threaded_get(path)
			_resources.erase(path)
	for path: String in _workers.keys():
		if WorkerThreadPool.is_task_completed(_workers[path]):
			WorkerThreadPool.wait_for_task_completion(_workers[path])
			_workers.erase(path)
			_collect_image(path)
	if textures.size() != count and not _retired:
		textures_changed.emit()
	if _resources.is_empty() and _workers.is_empty():
		set_process(false)
		if _retired:
			queue_free()


func retire() -> void:
	_retired = true
	textures.clear()
	if _resources.is_empty() and _workers.is_empty():
		queue_free()


func _exit_tree() -> void:
	for task: int in _workers.values():
		WorkerThreadPool.wait_for_task_completion(task)
	for path: String in _resources:
		ResourceLoader.load_threaded_get(path)
