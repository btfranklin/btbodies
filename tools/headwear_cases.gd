extends RefCounted
const CUTS := ["buzz", "bob", "wavy", "updo", "afro", "high_curls", "braid", "twin_braids",
	"half_up", "high_tail", "high_bun", "low_bun", "twists", "locs", "crown_loss", "bare",
	"shag", "straight", "ringlets", "cornrows", "mohawk", "bouffant", "twin_tails", "crew", "chignon"]


static func controls(cut: String, age: float, id: int) -> BTFaces.Controls:
	var e := BTFaces.Controls.new()
	e.age_years = age
	e.hair_style = cut
	e.hair_length = 1.1
	e.thinning = .81 if cut == "crown_loss" else 0.
	if id in [3, 7, 9, 11, 18] and age >= 25:
		e.beard_style = "full"
		e.beard_length = 1.
	return e
