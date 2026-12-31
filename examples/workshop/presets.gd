extends Control
## Local storage for named workshop snapshots. Names stay inside the JSON file.
signal closed

const MAX_NAME_LENGTH := 72

var storage_path := "user://character_presets.json"
var workshop
var entries: ItemList
var name_field: LineEdit
var status: Label
var load_button: Button
var update_button: Button
var rename_button: Button
var duplicate_button: Button
var delete_button: Button
var save_button: Button
var confirmation: ConfirmationDialog
var pending_name := ""
var pending_update := false
var storage_error := ""


func build(app):
	workshop = app
	entries = ItemList.new()
	name_field = LineEdit.new()
	confirmation = ConfirmationDialog.new()
	workshop.panel(self, 0, 0, 388, 824, workshop.SURFACE)
	workshop.panel(self, 0, 0, 1, 824, workshop.LINE)
	workshop.label(self, 32, 20, 220, 40, "Character presets", 23, workshop.BRIGHT)
	workshop.button(self, 258, 20, 96, 40, "Done", func(): closed.emit())
	workshop.label(self, 32, 74, 322, 28, "Saved characters", 16, workshop.MUTED)
	entries.add_theme_stylebox_override("panel", workshop.style(workshop.BASE, workshop.LINE))
	var selected_style: StyleBoxFlat = workshop.style(Color("173e40"), workshop.GREEN)
	entries.add_theme_stylebox_override("selected", selected_style)
	entries.add_theme_stylebox_override("selected_focus", selected_style)
	entries.add_theme_color_override("font_color", workshop.BRIGHT)
	entries.add_theme_color_override("font_selected_color", workshop.GREEN)
	entries.add_theme_constant_override("v_separation", 8)
	entries.item_selected.connect(func(_index): refresh_buttons())
	entries.item_activated.connect(func(_index): load_selected())
	workshop.put(self, entries, 32, 109, 322, 343)
	load_button = workshop.button(self, 32, 467, 156, 42, "Load", load_selected)
	update_button = workshop.button(self, 198, 467, 156, 42, "Update", confirm_change.bind(true))
	workshop.label(self, 32, 529, 322, 26, "New preset name", 16, workshop.MUTED)
	name_field.max_length = MAX_NAME_LENGTH
	name_field.placeholder_text = "Enter a name"
	name_field.add_theme_stylebox_override("normal", workshop.style(workshop.BASE, workshop.LINE))
	name_field.add_theme_stylebox_override("focus", workshop.style(workshop.BASE, workshop.GREEN))
	name_field.text_changed.connect(func(_value): refresh_buttons())
	name_field.text_submitted.connect(func(_value):
		if not save_button.disabled:
			save_current()
	)
	workshop.put(self, name_field, 32, 559, 322, 42)
	save_button = workshop.button(self, 32, 613, 156, 40, "Save new", save_current)
	rename_button = workshop.button(self, 198, 613, 156, 40, "Rename", rename_selected)
	duplicate_button = workshop.button(self, 32, 663, 156, 40, "Duplicate", duplicate_selected)
	delete_button = workshop.button(self, 198, 663, 156, 40, "Delete", confirm_change.bind(false))
	status = workshop.label(self, 32, 720, 322, 75, "", 15, workshop.MUTED)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirmation.confirmed.connect(apply_change)
	add_child(confirmation)


func open():
	name_field.clear()
	status.text = ""
	refresh_list(selected_name())
	show()


func selected_name() -> String:
	var indexes := entries.get_selected_items()
	return "" if indexes.is_empty() else entries.get_item_text(indexes[0])


func refresh_list(selection: String):
	var library := read_library()
	var names := library.keys()
	names.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
	entries.clear()
	for name in names:
		entries.add_item(name)
		entries.set_item_tooltip(entries.item_count - 1, name)
	var index := names.find(selection)
	if index >= 0:
		entries.select(index)
		entries.ensure_current_is_visible()
	elif not names.is_empty():
		entries.select(0)
	if not storage_error.is_empty():
		status.text = storage_error
	elif names.is_empty() and status.text.is_empty():
		status.text = "No presets yet. Enter a name to save this character."
	refresh_buttons()


func refresh_buttons():
	var selected := not selected_name().is_empty()
	var named := not name_field.text.strip_edges().is_empty()
	load_button.disabled = not selected
	update_button.disabled = not selected
	delete_button.disabled = not selected
	save_button.disabled = not named or not storage_error.is_empty()
	rename_button.disabled = not selected or not named
	duplicate_button.disabled = rename_button.disabled


func load_selected():
	var name := selected_name()
	var data := read_preset(name)
	if data.is_empty():
		status.text = storage_error if not storage_error.is_empty() else "Could not read this preset."
		return
	var error: String = workshop.restore_preset(data)
	if not error.is_empty():
		status.text = error
		return
	closed.emit()


func save_current():
	var name := name_field.text.strip_edges()
	finish(create_preset(name, workshop.capture_preset()), name, "Preset saved.")


func rename_selected():
	var name := name_field.text.strip_edges()
	finish(rename_preset(selected_name(), name), name, "Preset renamed.")


func duplicate_selected():
	var name := name_field.text.strip_edges()
	finish(duplicate_preset(selected_name(), name), name, "Preset duplicated.")


func finish(error: String, selection: String, message: String):
	if not error.is_empty():
		status.text = error
		return
	status.text = message
	name_field.clear()
	refresh_list(selection)


func confirm_change(update: bool):
	pending_name = selected_name()
	if pending_name.is_empty():
		return
	pending_update = update
	confirmation.title = "Update preset" if update else "Delete preset"
	confirmation.ok_button_text = "Update" if update else "Delete"
	confirmation.dialog_text = (
		"Replace the saved settings for “%s” with this character?" if update else "Delete “%s”?"
	) % pending_name
	confirmation.popup_centered(Vector2i(390, 150))


func apply_change():
	if pending_update:
		finish(update_preset(pending_name, workshop.capture_preset()), pending_name, "Preset updated.")
	else:
		finish(delete_preset(pending_name), "", "Preset deleted.")


func read_library() -> Dictionary:
	storage_error = ""
	if not FileAccess.file_exists(storage_path):
		return {}
	var file := FileAccess.open(storage_path, FileAccess.READ)
	if file:
		var parsed := JSON.new()
		if parsed.parse(file.get_as_text()) == OK and parsed.data is Dictionary:
			return parsed.data
	storage_error = "Could not read the preset library at %s." % storage_path
	return {}


func read_preset(name: String) -> Dictionary:
	var data: Variant = read_library().get(name)
	return data if data is Dictionary else {}


func write_library(library: Dictionary) -> String:
	var temporary := storage_path + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return "Could not open the preset library for writing."
	var written := file.store_string(JSON.stringify(library, "\t", false, true) + "\n")
	file.close()
	if written and DirAccess.rename_absolute(temporary, storage_path) == OK:
		return ""
	DirAccess.remove_absolute(temporary)
	return "Could not save the preset library."


func name_error(name: String, library: Dictionary) -> String:
	if name.is_empty() or name.length() > MAX_NAME_LENGTH:
		return "Enter a name between 1 and %d characters." % MAX_NAME_LENGTH
	for i in name.length():
		var point := name.unicode_at(i)
		if point < 32 or point == 127:
			return "Use a single line for the preset name."
	if library.has(name):
		return "A preset already has that name."
	return ""


func create_preset(name: String, data: Dictionary) -> String:
	name = name.strip_edges()
	var library := read_library()
	var error := name_error(name, library)
	if not storage_error.is_empty():
		return storage_error
	if not error.is_empty():
		return error
	library[name] = data
	return write_library(library)


func update_preset(name: String, data: Dictionary) -> String:
	var library := read_library()
	if not storage_error.is_empty():
		return storage_error
	if not library.has(name):
		return "The selected preset no longer exists."
	library[name] = data
	return write_library(library)


func rename_preset(previous: String, next: String) -> String:
	return copy_preset(previous, next, true)


func duplicate_preset(previous: String, next: String) -> String:
	return copy_preset(previous, next, false)


func copy_preset(previous: String, next: String, move: bool) -> String:
	var library := read_library()
	if not storage_error.is_empty():
		return storage_error
	if not library.has(previous):
		return "The selected preset no longer exists."
	next = next.strip_edges()
	var error := name_error(next, library)
	if not error.is_empty():
		return error
	library[next] = library[previous]
	if move:
		library.erase(previous)
	return write_library(library)


func delete_preset(name: String) -> String:
	var library := read_library()
	if not storage_error.is_empty():
		return storage_error
	if not library.erase(name):
		return "The selected preset no longer exists."
	return write_library(library)
