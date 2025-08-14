extends Control

@onready var model_option: OptionButton = $VBoxContainer/ModelContainer/ModelOption
@onready var microphone_option: OptionButton = $VBoxContainer/MicrophoneContainer/MicrophoneOption
@onready var record_button: Button = $VBoxContainer/RecordButton
@onready var play_button: Button = $VBoxContainer/PlaybackContainer/PlayButton
@onready var test_mic_button: Button = $VBoxContainer/PlaybackContainer/TestMicButton
@onready var status_label: Label = $VBoxContainer/StatusLabel
@onready var text_output: TextEdit = $VBoxContainer/TextOutputContainer/TextOutput

var audio_stream_player: AudioStreamPlayer
var audio_effect_record: AudioEffectRecord
var recording: AudioStreamWAV
var is_recording: bool = false
var selected_model: String = "tiny"
var selected_microphone_device: String = ""
var microphone_devices: Array = []
var is_testing_mic: bool = false

var floating_text_scene = preload("res://FloatingText.tscn")
var temp_audio_path: String
var whisper_models = {
	"tiny": "Tiny (39MB) - Fastest, less accurate",
	"base": "Base (74MB) - Good balance",
	"small": "Small (244MB) - Better accuracy", 
	"medium": "Medium (769MB) - High accuracy",
	"large": "Large (1550MB) - Best accuracy"
}

func _ready():
	setup_audio_recording()
	setup_model_options()
	setup_microphone_options()
	setup_audio_playback()
	record_button.pressed.connect(_on_record_button_pressed)
	play_button.pressed.connect(_on_play_button_pressed)
	test_mic_button.pressed.connect(_on_test_mic_button_pressed)
	model_option.item_selected.connect(_on_model_selected)
	microphone_option.item_selected.connect(_on_microphone_selected)
	
	temp_audio_path = OS.get_user_data_dir() + "/temp_audio.wav"

func setup_model_options():
	for key in whisper_models.keys():
		model_option.add_item(whisper_models[key])
	model_option.selected = 0

func _on_model_selected(index: int):
	selected_model = whisper_models.keys()[index]

func setup_microphone_options():
	microphone_devices.clear()
	microphone_option.clear()
	
	# Add default option
	microphone_option.add_item("Default Microphone")
	microphone_devices.append("Default")
	
	# Set default selection
	microphone_option.selected = 0
	selected_microphone_device = "Default"

func _on_microphone_selected(index: int):
	if index >= 0 and index < microphone_devices.size():
		selected_microphone_device = microphone_devices[index]
		status_label.text = "Microphone changed to: " + selected_microphone_device

func setup_audio_playback():
	audio_stream_player = AudioStreamPlayer.new()
	add_child(audio_stream_player)

func _on_play_button_pressed():
	if recording and audio_stream_player:
		audio_stream_player.stream = recording
		audio_stream_player.play()
		play_button.disabled = true
		status_label.text = "Playing recording..."
		
		# Re-enable button when playback finishes
		await audio_stream_player.finished
		play_button.disabled = false
		status_label.text = "Playback finished"

func _on_test_mic_button_pressed():
	if is_testing_mic:
		stop_mic_test()
	else:
		start_mic_test()

func start_mic_test():
	is_testing_mic = true
	test_mic_button.text = "Stop Test"
	status_label.text = "Testing microphone... Speak now to test"
	
	# Start recording for test
	audio_effect_record.set_recording_active(true)
	
	# Auto-stop after 3 seconds
	await get_tree().create_timer(3.0).timeout
	if is_testing_mic:
		stop_mic_test()

func stop_mic_test():
	is_testing_mic = false
	test_mic_button.text = "Test Microphone"
	
	audio_effect_record.set_recording_active(false)
	var test_recording = audio_effect_record.get_recording()
	
	if test_recording and test_recording.data.size() > 0:
		status_label.text = "Microphone test successful! Audio detected."
		# Play back the test recording
		if audio_stream_player:
			audio_stream_player.stream = test_recording
			audio_stream_player.play()
			await audio_stream_player.finished
			status_label.text = "Microphone test complete"
	else:
		status_label.text = "Microphone test failed - no audio detected"

func setup_audio_recording():
	# Add recording effect to Master bus to capture microphone input
	var master_bus_index = AudioServer.get_bus_index("Master")
	audio_effect_record = AudioEffectRecord.new()
	AudioServer.add_bus_effect(master_bus_index, audio_effect_record)

func _on_record_button_pressed():
	if not is_recording:
		start_recording()
	else:
		stop_recording()

func start_recording():
	is_recording = true
	record_button.text = "Stop Recording"
	status_label.text = "Recording... Speak now"
	
	audio_effect_record.set_recording_active(true)

func stop_recording():
	is_recording = false
	record_button.text = "Processing..."
	status_label.text = "Processing audio..."
	record_button.disabled = true
	
	audio_effect_record.set_recording_active(false)
	recording = audio_effect_record.get_recording()
	
	if recording:
		play_button.disabled = false  # Enable playback
		save_audio_and_transcribe()
	else:
		reset_ui()
		status_label.text = "No audio recorded"

func save_audio_and_transcribe():
	var audio_data = get_wav_data(recording)
	var file = FileAccess.open(temp_audio_path, FileAccess.WRITE)
	if file:
		file.store_buffer(audio_data)
		file.close()
		run_local_whisper()
	else:
		reset_ui()
		status_label.text = "Error: Could not save audio file"

func run_local_whisper():
	status_label.text = "Running Whisper transcription..."
	
	var command_options = [
		"whisper",
		"faster-whisper", 
		"python -m whisper"
	]
	
	for cmd in command_options:
		if check_whisper_installation(cmd):
			execute_whisper_command(cmd)
			return
	
	status_label.text = "Error: Whisper not found. Please install with: pip install openai-whisper"
	reset_ui()

func check_whisper_installation(command: String) -> bool:
	var output = []
	var base_cmd = command.split(" ")[0]
	OS.execute(base_cmd, ["--help"], output, true, true)
	return output.size() > 0

func execute_whisper_command(base_command: String):
	var args = []
	
	if base_command == "faster-whisper":
		args = ["--model", selected_model, "--output_format", "txt", temp_audio_path]
	else:
		args = [temp_audio_path, "--model", selected_model, "--output_format", "txt", "--output_dir", OS.get_user_data_dir()]
	
	var output = []
	var exit_code = OS.execute(base_command, args, output, true, true)
	
	if exit_code == 0:
		parse_whisper_output(output)
	else:
		reset_ui()
		status_label.text = "Error running Whisper. Exit code: " + str(exit_code)

func parse_whisper_output(output: Array):
	var transcribed_text = ""
	
	var txt_file_path = temp_audio_path.get_basename() + ".txt"
	var file = FileAccess.open(txt_file_path, FileAccess.READ)
	if file:
		transcribed_text = file.get_as_text().strip_edges()
		file.close()
	else:
		for line in output:
			if line is String and line.length() > 0:
				transcribed_text += line + " "
		transcribed_text = transcribed_text.strip_edges()
	
	if transcribed_text.length() > 0:
		display_text_at_mouse(transcribed_text)
		text_output.text = transcribed_text  # Display in text box
		status_label.text = "Transcription complete!"
	else:
		status_label.text = "No speech detected"
		text_output.text = ""
	
	reset_ui()
	cleanup_temp_files()

func get_wav_data(audio_stream: AudioStreamWAV) -> PackedByteArray:
	var data = audio_stream.data
	var wav_header = create_wav_header(data.size(), audio_stream.mix_rate, 1, 16)
	var wav_data = PackedByteArray()
	wav_data.append_array(wav_header)
	wav_data.append_array(data)
	return wav_data

func create_wav_header(data_size: int, sample_rate: int, channels: int, bits_per_sample: int) -> PackedByteArray:
	var header = PackedByteArray()
	
	header.append_array("RIFF".to_utf8_buffer())
	
	var file_size = data_size + 36
	header.append_array(int_to_bytes_le(file_size, 4))
	
	header.append_array("WAVE".to_utf8_buffer())
	header.append_array("fmt ".to_utf8_buffer())
	
	header.append_array(int_to_bytes_le(16, 4))
	header.append_array(int_to_bytes_le(1, 2))
	header.append_array(int_to_bytes_le(channels, 2))
	header.append_array(int_to_bytes_le(sample_rate, 4))
	
	var byte_rate = sample_rate * channels * bits_per_sample / 8
	header.append_array(int_to_bytes_le(byte_rate, 4))
	
	var block_align = channels * bits_per_sample / 8
	header.append_array(int_to_bytes_le(block_align, 2))
	header.append_array(int_to_bytes_le(bits_per_sample, 2))
	
	header.append_array("data".to_utf8_buffer())
	header.append_array(int_to_bytes_le(data_size, 4))
	
	return header

func int_to_bytes_le(value: int, byte_count: int) -> PackedByteArray:
	var bytes = PackedByteArray()
	for i in range(byte_count):
		bytes.append(value & 0xFF)
		value >>= 8
	return bytes

func cleanup_temp_files():
	if FileAccess.file_exists(temp_audio_path):
		DirAccess.remove_absolute(temp_audio_path)
	
	var txt_file_path = temp_audio_path.get_basename() + ".txt"
	if FileAccess.file_exists(txt_file_path):
		DirAccess.remove_absolute(txt_file_path)

func display_text_at_mouse(text: String):
	var mouse_pos = get_global_mouse_position()
	var floating_text = floating_text_scene.instantiate()
	get_tree().root.add_child(floating_text)
	floating_text.setup_text(text, mouse_pos)

func reset_ui():
	record_button.text = "Start Recording"
	record_button.disabled = false
	is_recording = false