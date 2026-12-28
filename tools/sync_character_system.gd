extends SceneTree

## Copy the character system in from a VoxelCharacterMaker checkout.
##
## Run from this project's folder (needs only Godot and git):
##
##   godot --headless --path . --script res://tools/sync_character_system.gd -- <VoxelCharacterMaker folder> [commit]
##
## The commit defaults to what that checkout has checked out (HEAD). The files come from git at that commit, not from
## the checkout's folders, so changes there that are not committed are never copied.
##
## What it does:
##   - copies core/, runtime/, assets/lowpoly/, assets/sweep/ (the sweep board's sounds) and assets/materials/ (the
##     starter textures a new game file is given) into this project at the same paths, .uid and .import files included;
##   - deletes files in those five folders here that the source no longer has (and folders left empty);
##   - writes the source commit to CHARACTER_SYSTEM_VERSION.
## Nothing else in this project is touched. Nothing is touched at all if the source cannot be read in full.
##
## The five folders are copies: never edit them here (CLAUDE.md). Fix the character system in VoxelCharacterMaker,
## commit it there, and run this again.

const FOLDERS: Array[String] = ["core", "runtime", "assets/lowpoly", "assets/sweep", "assets/materials"]
const VERSION_FILE := "CHARACTER_SYSTEM_VERSION"
## a file that has to be in the source, or it is not VoxelCharacterMaker
const MUST_HAVE := "runtime/game_character.gd"


func _initialize() -> void:
	var code := _run(OS.get_cmdline_user_args())
	quit(code)


func _run(args: PackedStringArray) -> int:
	if args.size() < 1 or args.size() > 2:
		return _fail("usage: godot --headless --path . --script res://tools/sync_character_system.gd -- " +
			"<VoxelCharacterMaker folder> [commit]")
	var project := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var source := args[0]
	if source.is_relative_path():
		source = project.path_join(source)
	source = source.simplify_path()
	var rev := args[1] if args.size() == 2 else "HEAD"

	if not DirAccess.dir_exists_absolute(source):
		return _fail("no folder %s" % source)
	var out := []
	if OS.execute("git", ["--version"], out, true) != 0:
		return _fail("git was not found: install git, or put it on the PATH")
	var commit := _git(source, ["rev-parse", "--verify", "--quiet", rev + "^{commit}"])
	if commit.is_empty():
		return _fail("%s is not a git checkout, or has no commit '%s'" % [source, rev])
	var source_top := _git(source, ["rev-parse", "--show-toplevel"]).simplify_path()
	var project_top := _git(project, ["rev-parse", "--show-toplevel"]).simplify_path()
	if not project_top.is_empty() and source_top == project_top:
		return _fail("%s is this project's own repository: give the VoxelCharacterMaker folder" % source)
	if _git(source, ["cat-file", "-e", "%s:%s" % [commit, MUST_HAVE]], true).begins_with("!"):
		return _fail("%s at %s has no %s: is it VoxelCharacterMaker?" % [source, commit.left(7), MUST_HAVE])

	# The five folders at that commit, as git has them, read whole before anything here changes.
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	var zip_path := OS.get_user_data_dir().path_join("character_system_%s.zip" % commit.left(12))
	var archive_args := ["-C", source, "-c", "core.autocrlf=false", "archive", "--format=zip", "-o", zip_path, commit, "--"]
	archive_args.append_array(FOLDERS)
	out = []
	if OS.execute("git", archive_args, out, true) != 0:
		DirAccess.remove_absolute(zip_path)
		return _fail("git archive failed (does %s have %s?):\n%s" % [commit.left(7), ", ".join(FOLDERS), "".join(out)])
	var files := _read_zip(zip_path)
	DirAccess.remove_absolute(zip_path)
	if files.is_empty():
		return _fail("could not read the files from git")
	for folder in FOLDERS:
		var found := false
		for path in files:
			if String(path).begins_with(folder + "/"):
				found = true
				break
		if not found:
			return _fail("the source has no %s/ at %s" % [folder, commit.left(7)])

	# Write what changed, delete what is gone.
	var added := 0
	var changed := 0
	var same := 0
	for path in files:
		var target := project.path_join(path)
		var bytes: PackedByteArray = files[path]
		if FileAccess.file_exists(target):
			if FileAccess.get_file_as_bytes(target) == bytes:
				same += 1
				continue
			changed += 1
		else:
			added += 1
		var err := DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		if err != OK:
			return _fail("cannot make the folder %s (%s)" % [target.get_base_dir(), error_string(err)])
		var f := FileAccess.open(target, FileAccess.WRITE)
		if f == null:
			return _fail("cannot write %s (%s)" % [target, error_string(FileAccess.get_open_error())])
		f.store_buffer(bytes)
		f.close()

	var removed: Array[String] = []
	for folder in FOLDERS:
		for path in _files_under(project, folder):
			if not files.has(path):
				var err := DirAccess.remove_absolute(project.path_join(path))
				if err != OK:
					return _fail("cannot delete %s (%s)" % [path, error_string(err)])
				removed.append(path)
		_remove_empty_folders(project.path_join(folder), true)

	var v := FileAccess.open(project.path_join(VERSION_FILE), FileAccess.WRITE)
	if v == null:
		return _fail("cannot write %s" % VERSION_FILE)
	v.store_string(commit + "\n")
	v.close()

	var subject := _git(source, ["log", "-1", "--format=%s", commit])
	print("Character system copied from %s" % source)
	print("  commit   %s  %s" % [commit.left(7), subject])
	print("  files    %d: %d new, %d changed, %d the same, %d deleted" % [files.size(), added, changed, same, removed.size()])
	for path in removed:
		print("  deleted  %s" % path)
	print("  wrote    %s" % VERSION_FILE)
	if added > 0 or changed > 0 or not removed.is_empty():
		print("Next: let Godot see the new files (open the editor once, or: godot --headless --path . --import)")
	return 0


## Every file in a zip: {path: bytes}. Folders are left out.
func _read_zip(zip_path: String) -> Dictionary:
	var reader := ZIPReader.new()
	if reader.open(zip_path) != OK:
		return {}
	var files := {}
	for path in reader.get_files():
		if path.ends_with("/"):
			continue
		files[path] = reader.read_file(path)
	reader.close()
	return files


## Every file under a folder of the project, as paths from the project's folder ("core/wardrobe.gd").
func _files_under(project: String, folder: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(project.path_join(folder))
	if dir == null:
		return found
	dir.include_hidden = true
	for name in dir.get_files():
		found.append(folder.path_join(name))
	for name in dir.get_directories():
		found.append_array(_files_under(project, folder.path_join(name)))
	return found


## Delete folders that hold nothing, from the bottom up (the top one only if asked).
func _remove_empty_folders(path: String, keep_top: bool) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.include_hidden = true
	for name in dir.get_directories():
		_remove_empty_folders(path.path_join(name), false)
	if not keep_top and dir.get_files().is_empty() and dir.get_directories().is_empty():
		DirAccess.remove_absolute(path)


## Run git in a folder; its output, trimmed. With quiet_fail, a failure comes back as "!" and the output.
func _git(folder: String, args: Array, quiet_fail: bool = false) -> String:
	var out := []
	var full := ["-C", folder]
	full.append_array(args)
	var code := OS.execute("git", full, out, true)
	var text := "".join(out).strip_edges()
	if code != 0:
		return "!" + text if quiet_fail else ""
	return text


func _fail(message: String) -> int:
	printerr("sync_character_system: " + message)
	return 1
