extends Control

@onready var label: Label = $Panel/Label
@onready var close_button: Button = $Panel/CloseButton
@onready var panel: Panel = $Panel

var fade_timer: Timer
var is_dragging: bool = false
var drag_offset: Vector2

func _ready():
	close_button.pressed.connect(_on_close_button_pressed)
	
	fade_timer = Timer.new()
	add_child(fade_timer)
	fade_timer.wait_time = 10.0
	fade_timer.one_shot = true
	fade_timer.timeout.connect(_on_fade_timeout)
	fade_timer.start()
	
	panel.gui_input.connect(_on_panel_gui_input)

func setup_text(text: String, position: Vector2):
	label.text = text
	global_position = position
	
	var text_size = label.get_theme_default_font().get_string_size(
		text, 
		HORIZONTAL_ALIGNMENT_LEFT, 
		-1, 
		label.get_theme_default_font_size()
	)
	
	var panel_width = max(text_size.x + 20, 100)
	var panel_height = max(text_size.y + 10, 50)
	
	panel.size = Vector2(panel_width, panel_height)
	panel.position = Vector2(-panel_width / 2, -panel_height / 2)

func _on_close_button_pressed():
	queue_free()

func _on_fade_timeout():
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 2.0)
	tween.tween_callback(queue_free)

func _on_panel_gui_input(event: InputEvent):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				is_dragging = true
				drag_offset = global_position - get_global_mouse_position()
			else:
				is_dragging = false
	
	elif event is InputEventMouseMotion and is_dragging:
		global_position = get_global_mouse_position() + drag_offset

func _input(event: InputEvent):
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			queue_free()
