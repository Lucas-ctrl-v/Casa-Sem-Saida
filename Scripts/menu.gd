extends Control

@export var ending := false
@onready var buttons: VBoxContainer = $Content/Buttons
var starting := false

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_credits(ending)
	if ending:
		modulate.a = 0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.55)

func _show_credits(show_credit: bool) -> void:
	$Content/Title.text = "Você escapou." if ending else ("Créditos" if show_credit else "Casa\nSem Saída")
	$Content/Story.visible = ending
	$Content/Credit.visible = show_credit
	buttons.get_node("Play").visible = not show_credit
	buttons.get_node("Credits").visible = not show_credit
	buttons.get_node("Quit").visible = not show_credit
	buttons.get_node("Back").visible = show_credit
	var first: Button = buttons.get_node("Back" if show_credit else "Play")
	first.grab_focus()

func _open_credits() -> void:
	_show_credits(true)

func _return_to_menu() -> void:
	if ending:
		get_tree().change_scene_to_file("res://Scenes/Menu.tscn")
	else:
		_show_credits(false)
		buttons.get_node("Credits").grab_focus()

func _start_game() -> void:
	if starting:
		return
	starting = true
	for button: Button in buttons.get_children():
		button.disabled = true
	buttons.get_node("Play").text = "Carregando…"
	var fade := create_tween()
	fade.tween_property($Ambience, "volume_db", -55.0, 0.22)
	await fade.finished
	get_tree().change_scene_to_file("res://Scenes/Main.tscn")

func _quit_game() -> void:
	get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and $Content/Credit.visible:
		get_viewport().set_input_as_handled()
		_return_to_menu()
