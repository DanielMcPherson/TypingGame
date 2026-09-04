# res://editor_focus_fix.gd
extends Node

func _ready() -> void:
	if OS.has_feature("editor"):
		call_deferred("_focus_game_window")

func _focus_game_window() -> void:
	DisplayServer.window_move_to_foreground()
	DisplayServer.window_request_attention()
