extends Control
## Distances are stored in metres. Show smaller offsets in cm or mm.
signal changed
signal closed
const Route := preload("res://examples/route.gd")
const FIELDS := {
	"speed": ["Travel speed", .6, 2.8, .05, 1., "%.2f m/s"],
	"turn": ["Turn angle", -100., 100., 1., 1., "%+.0f°"],
	"gaze": ["Look target", -1., 1., .05, 1., "%+.2f m"],
	"reach": ["Case offset", -.025, .025, .001, 1000., "%+.0f mm"],
	"seat": ["Seat height", .40, .50, .005, 100., "%.1f cm"],
	"rise": ["Step height", .13, .19, .005, 100., "%.1f cm"],
	"depth": ["Tread depth", .30, .39, .005, 100., "%.1f cm"],
	"rung": ["Rung spacing", .24, .30, .005, 100., "%.1f cm"],
}
const TASK_FIELDS := {
	"Idle and look": ["gaze"],
	"Walk and run": ["speed", "turn"],
	"Turn": ["turn"],
	"Carry case": ["reach"],
	"Sit and stand": ["seat"],
	"Stairs": ["rise", "depth"],
	"Ladder": ["rung"],
}
var values := Route.DEFAULTS.duplicate()
var rows := {}
var sliders := {}
var readouts := {}
var title: Label
var reset := Button.new()


func build(workshop):
	workshop.panel(self, 0, 0, 388, 824, workshop.SURFACE)
	workshop.panel(self, 0, 0, 1, 824, workshop.LINE)
	workshop.label(self, 32, 20, 220, 40, "Motion targets", 25, workshop.BRIGHT)
	workshop.button(self, 258, 20, 96, 40, "Done", func(): closed.emit())
	title = workshop.label(self, 32, 76, 322, 30, "", 17, workshop.GREEN)
	for key in FIELDS:
		var field: Array = FIELDS[key]
		var row := Control.new()
		workshop.put(self, row, 32, 0, 322, 68)
		workshop.label(row, 0, 0, 190, 26, field[0], 16, workshop.BRIGHT)
		var value: Label = workshop.label(row, 195, 0, 127, 26, "", 16, workshop.MUTED)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var slider := HSlider.new()
		slider.min_value = field[1]
		slider.max_value = field[2]
		slider.step = field[3]
		slider.value = values[key]
		var fill := StyleBoxFlat.new()
		fill.bg_color = workshop.GREEN
		fill.set_corner_radius_all(4)
		fill.set_content_margin_all(3.)
		slider.add_theme_stylebox_override("grabber_area", fill)
		slider.add_theme_stylebox_override("grabber_area_highlight", fill)
		slider.value_changed.connect(edit.bind(key))
		workshop.put(row, slider, 0, 27, 322, 34)
		rows[key] = row
		sliders[key] = slider
		readouts[key] = value
	workshop.button(self, 32, 735, 322, 48, "Reset all targets", restore, reset)


func open(task: String):
	title.text = task
	var keys: Array = TASK_FIELDS.get(task, FIELDS.keys())
	var y := 122
	for key in FIELDS:
		rows[key].visible = key in keys
		if rows[key].visible:
			rows[key].position.y = y
			y += 74
	refresh()
	show()


func refresh():
	for key in FIELDS:
		var field: Array = FIELDS[key]
		sliders[key].set_value_no_signal(values[key])
		readouts[key].text = field[5] % (values[key] * field[4])
	reset.disabled = values == Route.DEFAULTS


func edit(value: float, key: String):
	values[key] = value
	refresh()
	changed.emit()


func restore():
	values = Route.DEFAULTS.duplicate()
	refresh()
	changed.emit()
