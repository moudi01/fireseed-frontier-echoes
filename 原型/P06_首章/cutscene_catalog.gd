extends RefCounted

const TABLE := preload("res://cutscene_sequences.json")
const Ado := preload("res://ado_story.gd")

# All replay gates are read-only projections of the currently opened campaign.
static func unlocked(key: String, view: Dictionary, opening_seen: bool) -> bool:
	if key == "opening":
		return opening_seen and not view.get("opening_lines", []).is_empty()
	var value: Variant = view
	for field in key.split("."):
		if not value is Dictionary:
			return false
		value = value.get(field)
	return value is bool and value


static func sequence(id: String, view: Dictionary) -> Dictionary:
	for entry: Dictionary in TABLE.data:
		if entry.id != id:
			continue
		var result := entry.duplicate(true)
		for beat: Dictionary in result.beats:
			var source := str(beat.get("source", ""))
			var key := source.get_slice(":", 1)
			if source.begins_with("opening:"):
				for row: Dictionary in view.get("opening_lines", []):
					if row.id == key:
						beat.lines = [row.text]
						beat.speaker = row.speaker
						break
			elif source.begins_with("chapter:"):
				for row: Dictionary in view.get("chapter", {}).get("history", []):
					if row.id == key:
						beat.lines = [row.text]
						break
			elif source.begins_with("ado:"):
				beat.lines = Ado.STORY.get(key, [])
			if beat.get("lines", []).is_empty():
				return {}
		return result
	return {}
