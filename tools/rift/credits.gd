extends SceneTree
## Export the exact notices shipped with the running engine.
func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	var file=FileAccess.open("res://build/Godot-LICENSE.txt",FileAccess.WRITE)
	if file==null:
		printerr("Unable to open license output")
		quit(1)
		return
	file.store_line("Godot Engine "+Engine.get_version_info().string+"  |  https://godotengine.org/license/")
	file.store_line(Engine.get_license_text())
	file.store_line("\nThird-party notices included in the engine\n")
	for dep in Engine.get_copyright_info():
		file.store_line("\n"+dep.name)
		for part in dep.parts:
			for copyright in part.copyright:
				file.store_line("  "+copyright)
			file.store_line("  "+part.license)
	file.store_line("\nLicense terms\n")
	var licenses=Engine.get_license_info()
	for key in licenses:
		file.store_line("\n"+key+"\n"+licenses[key])
	file.close()
	print("Generated engine notices.")
	quit()
