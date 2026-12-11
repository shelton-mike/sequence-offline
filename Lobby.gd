extends Control

@onready var host_btn: Button = find_child("HostButton", true, false)
@onready var join_btn: Button = find_child("JoinButton", true, false)
@onready var title_label: Label = find_child("TitleLabel", true, false)
@onready var status_label: Label = find_child("StatusLabel", true, false)
@onready var cancel_btn: Button = find_child("CancelButton", true, false)

const GAME_SCENE_PATH := "res://GameBoard.tscn"

func _ready() -> void:
	_apply_large_mobile_styling()

	if host_btn:
		host_btn.pressed.connect(_on_host_pressed)
	if join_btn:
		join_btn.pressed.connect(_on_join_pressed)
	if cancel_btn:
		cancel_btn.pressed.connect(_on_cancel_pressed)

	NetworkSync.connection_status_changed.connect(_on_status_changed)
	NetworkSync.match_ready.connect(_on_match_ready)

func _apply_large_mobile_styling() -> void:
	# Widen the button column and add generous vertical spacing for portrait screens
	var vbox: VBoxContainer = find_child("VBoxContainer", true, false)
	if vbox:
		vbox.custom_minimum_size = Vector2(560, 0)
		vbox.add_theme_constant_override("separation", 32)

	if title_label:
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_label.add_theme_font_size_override("font_size", 52)

	if host_btn:
		host_btn.custom_minimum_size = Vector2(560, 120)
		host_btn.add_theme_font_size_override("font_size", 34)

	if join_btn:
		join_btn.custom_minimum_size = Vector2(560, 120)
		join_btn.add_theme_font_size_override("font_size", 34)

	if status_label:
		status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status_label.add_theme_font_size_override("font_size", 28)

	if cancel_btn:
		cancel_btn.custom_minimum_size = Vector2(560, 96)
		cancel_btn.add_theme_font_size_override("font_size", 30)

func _on_host_pressed() -> void:
	_set_searching_state(true)
	status_label.text = "Starting Host..."
	NetworkSync.host_game()

func _on_join_pressed() -> void:
	_set_searching_state(true)
	status_label.text = "Starting Search..."
	NetworkSync.join_game()

func _on_cancel_pressed() -> void:
	NetworkSync.cancel_or_leave()
	_set_searching_state(false)
	status_label.text = "Ready to pair"

func _set_searching_state(searching: bool) -> void:
	if host_btn:
		host_btn.disabled = searching
	if join_btn:
		join_btn.disabled = searching
	if cancel_btn:
		cancel_btn.visible = searching

func _on_status_changed(text: String, _connected: bool) -> void:
	if status_label:
		status_label.text = text

func _on_match_ready() -> void:
	get_tree().change_scene_to_file(GAME_SCENE_PATH)
