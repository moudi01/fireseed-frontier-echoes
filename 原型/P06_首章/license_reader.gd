extends AcceptDialog

# Only these files in the installed package are offered in the reader.
const Documents := [
	["随包说明", "README_许可说明.txt"],
	["素材来源", "licenses/p06-asset-sources.txt"],
	["Godot 引擎", "licenses/godot-4.7.2/LICENSE.txt"],
	["内置组件版权", "licenses/godot-4.7.2/COPYRIGHT.json"],
	["第三方许可", "licenses/godot-4.7.2/THIRD_PARTY_LICENSES.txt"],
	["Python 运行时", "sidecar/runtime/LICENSE.txt"],
]
const MaxDocumentBytes := 2 * 1024 * 1024

var _section := OptionButton.new()
var _location := Label.new()
var _body := TextEdit.new()


func _ready() -> void:
	title = "开源与素材许可"
	exclusive = true
	transient = true
	ok_button_text = "返回设置"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	add_child(column)
	for document: Array in Documents:
		_section.add_item(document[0])
	_section.accessibility_name = "选择许可文件"
	_section.item_selected.connect(_read_document)
	column.add_child(_section)
	_location.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_location)
	_body.editable = false
	_body.add_theme_color_override("font_readonly_color", Color("eee3ce"))
	_body.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.accessibility_name = "许可正文"
	column.add_child(_body)


func present(large: bool) -> void:
	var text_size := 24 if large else 18
	_section.add_theme_font_size_override("font_size", text_size)
	_body.add_theme_font_size_override("font_size", text_size)
	_location.add_theme_font_size_override("font_size", 19 if large else 15)
	get_ok_button().add_theme_font_size_override("font_size", text_size)
	_section.select(0)
	_read_document(0)
	popup_centered_clamped(Vector2i(900, 630), 0.9)
	_section.grab_focus()


func _read_document(index: int) -> void:
	var relative: String = Documents[index][1]
	_location.text = relative
	var base := OS.get_executable_path().get_base_dir()
	var file := FileAccess.open(base.path_join(relative), FileAccess.READ)
	var text := ""
	if file != null and file.get_length() > 0 and file.get_length() <= MaxDocumentBytes:
		text = file.get_as_text()
	if text.strip_edges().is_empty():
		text = "未能读取随包文件“%s”。请从完整安装包恢复该文件。" % relative
		if relative == "licenses/godot-4.7.2/LICENSE.txt":
			text += "\n\n当前引擎内置的许可正文\n\n" + Engine.get_license_text()
	_body.text = text
	_body.set_caret_line(0)
	_body.scroll_vertical = 0.0
