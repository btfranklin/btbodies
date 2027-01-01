extends RefCounted
## Keep elapsed task seconds independent of calendar age. A keyed task
## can explicitly direct age, weight or training on both panes.
const Editor := preload("res://addons/btfaces/history_editor.gd")
const SHARED := ["weight", "training"]


static func sample(data: Dictionary, index: int, task: Dictionary) -> Dictionary:
	if not data:
		return {}
	var values := Editor.sample(data,index,task.get("age_years",data.age))
	for key in SHARED:
		if task.has(key):
			values[key] = task[key]
	return values


static func resolve(person: Seedpath.Seed, data: Dictionary, index: int, task: Dictionary) -> Dictionary:
	if not data:
		return {"condition":task,"limits":[]}
	var result := BTHumanoids.History.resolve(person,sample(data,index,task),task)
	if not task.has("age_years"):
		result.condition["age_years"] = data.age
	else:
		result.limits.append("The condition timeline controls age.")
	return result


static func example(variable: String, data: Dictionary, index: int, has_task: bool) -> String:
	var side: String = Editor.SIDES[index if data.paired else 0]
	var keys := JSON.stringify(data[side],"",false,true)
	var task := variable + "_task"
	var values := variable + "_history"
	var code := "var %s := %s\n" % [task,"condition.duplicate(true)" if has_task else "{}"]
	code += '%s.get_or_add("age_years", %s)\n' % [task,var_to_str(data.age)]
	code += "var %s := BTFaces.History.new(%s).sample(%s.age_years)\n" % [values, keys, task]
	if has_task:
		for key in SHARED:
			code += 'if %s.has("%s"):\n\t%s.%s = %s.%s\n' % [task,key,values,key,task,key]
	code += "%s.set_condition(BTHumanoids.History.resolve(person, %s, %s).condition)\n" % [variable,values,task]
	return code
