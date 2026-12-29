extends SceneTree
## Writes the license of Godot and of everything built into it to a file. Has to be included with the game.


func _initialize() -> void:
	var text := "This game uses Godot Engine, https://godotengine.org\n\n" + Engine.get_license_text()
	text += "\n\nParts of Godot come from other projects:\n"
	for part in Engine.get_copyright_info():
		text += "\n" + part.name + "\n"
		for p in part.parts:
			for who in p.copyright:
				text += "    Copyright (c) " + who + "\n"
			text += "    License: " + p.license + "\n"
	var all := Engine.get_license_info()
	for name in all:
		text += "\n\n---- " + name + " ----\n\n" + all[name] + "\n"
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(text)
	f.close()
	quit()
