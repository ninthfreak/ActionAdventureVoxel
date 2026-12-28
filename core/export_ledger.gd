class_name ExportLedger
extends RefCounted

## What an export wrote into one of the game's folders, so the next one can take away what is no longer in the game
## file (a block, object, material, icon or portrait deleted in the editor) and nothing else: a file the game put in
## the same folder is never on the list, so it is never touched (owner, 2026-12: "Clean up exports next").
##
## The list is a hidden file in the folder, `.exported`: the file names written there, relative to it. Godot leaves
## a hidden file out of its project, so the game never sees it. A folder exported before there was a list has none:
## that first time nothing is taken away.

const FILE := ".exported"


## After an export into `folder`: take away each file the last export wrote whose name is not in `keep` (the files of
## everything still in the game file, whether or not it was written this time: one that could not be exported now
## keeps the file it had), and a folder that leaves empty; then list `written` and the kept files of the last list.
## Returns the names taken away.
static func prune(folder: String, keep: Array, written: Array) -> Array[String]:
	var removed: Array[String] = []
	var listed: Array[String] = []
	for name in written:
		if not listed.has(String(name)):
			listed.append(String(name))
	for name in last(folder):
		var path := folder.path_join(name)
		if keep.has(name):
			if not listed.has(name) and FileAccess.file_exists(path):
				listed.append(name)
			continue
		if not _inside(name) or not FileAccess.file_exists(path):
			continue
		if DirAccess.remove_absolute(path) == OK:
			removed.append(name)
			var dir := path.get_base_dir()
			if dir != folder and DirAccess.get_files_at(dir).is_empty() and DirAccess.get_directories_at(dir).is_empty():
				DirAccess.remove_absolute(dir)
	listed.sort()
	var file := FileAccess.open(folder.path_join(FILE), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(listed, "\t") + "\n")
		file.close()
	return removed


## The file names the last export into `folder` wrote; none if it kept no list.
static func last(folder: String) -> Array[String]:
	var out: Array[String] = []
	var path := folder.path_join(FILE)
	if not FileAccess.file_exists(path):
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Array:
		for name in parsed:
			if name is String:
				out.append(name)
	return out


## A name in the list must lie in the folder: a list edited by hand ("../x") takes nothing away outside it.
static func _inside(name: String) -> bool:
	return not name.is_empty() and not name.begins_with("/") and not name.contains("..") and not name.contains(":") \
		and not name.contains("\\")
