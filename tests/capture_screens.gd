extends SceneTree
## Windowed screenshots of the real title, countdown, play, and result screens.
## Run: godot --path . --script res://tests/capture_screens.gd

var main
var out_dir := "res://screenshots"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	out_dir = ProjectSettings.globalize_path(out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	var scene: PackedScene = load("res://main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	main.set_process(false)
	await process_frame
	await process_frame
	await _shot("01_title.png")

	main.start_match(20261229, 1)
	main.set_process(false)
	await _shot("02_countdown.png")

	main.start_match(20261229, 1)
	main.set_process(false)
	main.debug_fast_forward(18.0, true)
	await _shot("03_play.png")

	main.debug_fast_forward(120.0, true)
	await _shot("04_results.png")

	print("SCREENSHOTS_WRITTEN ", out_dir)
	main.queue_free()
	await process_frame
	quit(0)


func _shot(file_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null:
		print("NO_IMAGE ", file_name)
		return
	var path: String = out_dir.path_join(file_name)
	var err: int = image.save_png(path)
	print("SHOT ", file_name, " err=", err, " size=", image.get_size())
