extends Control

@onready var model_option: OptionButton = $VBoxContainer/ModelContainer/ModelOption
@onready var microphone_option: OptionButton = $VBoxContainer/MicrophoneContainer/MicrophoneOption
@onready var record_button: Button = $VBoxContainer/RecordButton
@onready var play_button: Button = $VBoxContainer/PlaybackContainer/PlayButton
@onready var test_mic_button: Button = $VBoxContainer/PlaybackContainer/TestMicButton
@onready var status_label: Label = $VBoxContainer/StatusLabel
@onready var text_output: TextEdit = $VBoxContainer/TextOutputContainer/TextOutput

var audio_stream_player: AudioStreamPlayer
var mic_player: AudioStreamPlayer
var audio_effect_record: AudioEffectRecord
var recording: AudioStreamWAV
var is_recording: bool = false
var selected_model: String = "tiny"
var selected_microphone_device: String = ""
var microphone_devices: Array = []
var is_testing_mic: bool = false
var whisper_cmd: String = ""
var is_streaming: bool = false
var is_processing: bool = false
var chunk_duration: float = 3.0
var accumulated_text: String = ""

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
	detect_whisper_once()
	setup_streaming()
	record_button.pressed.connect(_on_record_button_pressed)
	play_button.pressed.connect(_on_play_button_pressed)
	test_mic_button.pressed.connect(_on_test_mic_button_pressed)
	model_option.item_selected.connect(_on_model_selected)
	microphone_option.item_selected.connect(_on_microphone_selected)
	
	temp_audio_path = OS.get_user_data_dir() + "/temp_audio.wav"
	status_label.text = "Ready. Press 'Start Streaming' to begin voice transcription."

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
	# Ensure a dedicated "Record" bus exists
	var bus_name := "Record"
	if AudioServer.get_bus_index(bus_name) == -1:
		AudioServer.add_bus(AudioServer.get_bus_count())
		AudioServer.set_bus_name(AudioServer.get_bus_count() - 1, bus_name)

	# Add the recording effect to that bus (not Master)
	var record_bus_index := AudioServer.get_bus_index(bus_name)
	audio_effect_record = AudioEffectRecord.new()
	AudioServer.add_bus_effect(record_bus_index, audio_effect_record)

	# Create a microphone player and route it into the "Record" bus
	# But don't start it yet - wait for user to press "Start Streaming"
	mic_player = AudioStreamPlayer.new()
	mic_player.stream = AudioStreamMicrophone.new()
	mic_player.bus = bus_name
	add_child(mic_player)

func setup_streaming():
	pass

func start_streaming():
	if not whisper_cmd.is_empty():
		is_streaming = true
		# Start the microphone player
		mic_player.play()
		audio_effect_record.set_recording_active(true)
		process_streaming_chunks()

func stop_streaming():
	is_streaming = false
	audio_effect_record.set_recording_active(false)
	# Stop the microphone player
	mic_player.stop()

func process_streaming_chunks():
	while is_streaming:
		await get_tree().create_timer(chunk_duration).timeout
		if is_streaming and not is_processing:
			process_audio_chunk()

func process_audio_chunk():
	is_processing = true

	recording = audio_effect_record.get_recording()

	if recording and recording.get_length() > 0.0:
		save_audio_chunk_and_transcribe()

	# Reset for next chunk
	audio_effect_record.set_recording_active(false)
	await get_tree().create_timer(0.05).timeout
	audio_effect_record.set_recording_active(true)

	is_processing = false

func save_audio_chunk_and_transcribe():
	var chunk_path = OS.get_user_data_dir() + "/audio_chunk.wav"
	if recording:
		recording.save_to_wav(chunk_path)
		run_local_whisper_chunk(chunk_path)
	else:
		status_label.text = "Error: No recording available"

func run_local_whisper_chunk(audio_file_path: String):
	if whisper_cmd.is_empty():
		return
	
	execute_whisper_command_chunk(whisper_cmd, audio_file_path)

func execute_whisper_command_chunk(command: String, audio_file_path: String):
	var output: Array = []
	var exe: String
	var args: Array = []

	if command == "faster-whisper":
		exe = "faster-whisper"
		args = ["--model", selected_model, "--output_format", "txt", audio_file_path]
	elif command == "whisper":
		exe = "whisper"
		args = [audio_file_path, "--model", selected_model, "--output_format", "txt", "--output_dir", OS.get_user_data_dir()]
	elif command.begins_with("python"):
		var parts := command.split(" ")
		exe = parts[0]
		args = parts.slice(1, parts.size())
		args.append_array([audio_file_path, "--model", selected_model, "--output_format", "txt", "--output_dir", OS.get_user_data_dir()])
	else:
		status_label.text = "Unknown whisper command"
		return

	var exit_code := OS.execute(exe, args, output, true, false)

	if exit_code == 0:
		parse_whisper_output_chunk(output, audio_file_path, command)
	else:
		status_label.text = "Error running Whisper chunk. Exit code: " + str(exit_code)

func parse_whisper_output_chunk(output: Array, audio_file_path: String, command: String):
	var transcribed_text := ""
	var used_file := false
	
	# First try to read from the generated .txt file (cleaner output)
	if command == "whisper" or command.find("whisper") != -1 and command != "faster-whisper":
		var txt_file_path := OS.get_user_data_dir().path_join(audio_file_path.get_file() + ".txt")
		if not FileAccess.file_exists(txt_file_path):
			txt_file_path = audio_file_path + ".txt"
		if FileAccess.file_exists(txt_file_path):
			var f := FileAccess.open(txt_file_path, FileAccess.READ)
			transcribed_text = f.get_as_text().strip_edges()
			f.close()
			used_file = true

	# If no file was found, use console output but clean it up
	if not used_file:
		for line in output:
			if line is String and line.length() > 0:
				transcribed_text += line + " "
		transcribed_text = transcribed_text.strip_edges()

	# Clean up the transcribed text to remove timestamps and warnings
	transcribed_text = clean_whisper_output(transcribed_text)

	# Only update if we have clean transcribed text
	if transcribed_text.length() > 0:
		accumulated_text = transcribed_text if accumulated_text.is_empty() else accumulated_text + " " + transcribed_text
		text_output.text = accumulated_text
		display_text_at_mouse(transcribed_text)  # Show only the new chunk as floating text
		status_label.text = "Transcribing... [" + transcribed_text + "]"
	else:
		# If we got no clean text, there might be an issue - check raw output for debugging
		var raw_output_preview = ""
		for line in output:
			if line is String and line.length() > 0:
				raw_output_preview += line.substr(0, 50) + "... "
				break
		if raw_output_preview.length() > 0:
			print("Raw whisper output preview: " + raw_output_preview)

	cleanup_chunk_files(audio_file_path)

func clean_whisper_output(raw_text: String) -> String:
	var lines = raw_text.split("\n")
	var clean_text = ""
	
	for line in lines:
		line = line.strip_edges()
		
		# Skip completely empty lines
		if line.length() == 0:
			continue
			
		# Skip file paths and Python warnings
		if line.find("\\") != -1 and line.find(".py") != -1:
			continue
			
		# Skip warning messages
		if line.find("UserWarning") != -1 or line.find("warnings.warn") != -1:
			continue
			
		# Skip FP16/FP32 messages
		if line.find("FP16") != -1 or line.find("FP32") != -1:
			continue
			
		# Skip language detection messages
		if line.find("Detecting language") != -1 or line.find("Detected language") != -1:
			continue
			
		# Skip timestamp lines (format: [00:00.000 --> 00:03.000])
		if line.begins_with("[") and line.find("-->") != -1:
			# Check if there's text after the timestamp
			var timestamp_end = line.find("]")
			if timestamp_end != -1 and timestamp_end < line.length() - 1:
				var text_part = line.substr(timestamp_end + 1).strip_edges()
				if text_part.length() > 0:
					if clean_text.length() > 0:
						clean_text += " "
					clean_text += text_part
			continue
			
		# Add any remaining valid text
		if clean_text.length() > 0:
			clean_text += " "
		clean_text += line
	
	return clean_text.strip_edges()

func cleanup_chunk_files(audio_file_path: String):
	if FileAccess.file_exists(audio_file_path):
		DirAccess.remove_absolute(audio_file_path)
	
	var txt_file_path = audio_file_path + ".txt"
	if FileAccess.file_exists(txt_file_path):
		DirAccess.remove_absolute(txt_file_path)

func _on_record_button_pressed():
	if not is_streaming:
		start_streaming()
		record_button.text = "Stop Streaming"
		status_label.text = "Streaming... Speak continuously"
	else:
		stop_streaming()
		record_button.text = "Start Streaming"
		status_label.text = "Streaming stopped"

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
	await get_tree().create_timer(0.05).timeout
	recording = audio_effect_record.get_recording()
	
	if recording and recording.get_length() > 0.0:
		play_button.disabled = false  # Enable playback
		save_audio_and_transcribe()
	else:
		reset_ui()
		status_label.text = "No audio recorded"

func save_audio_and_transcribe():
	if recording:
		recording.save_to_wav(temp_audio_path)
		run_local_whisper()
	else:
		reset_ui()
		status_label.text = "Error: No recording available"

func detect_whisper_once():
	status_label.text = "Detecting Whisper installation..."
	
	# Try Python-based commands first since they're most likely to work
	var python_commands = ["python -m whisper", "python3 -m whisper"]
	for cmd in python_commands:
		if check_whisper_installation(cmd):
			whisper_cmd = cmd
			status_label.text = "Found Whisper: " + cmd
			return
	
	# Then try standalone commands (these might not be installed)
	var standalone_commands = ["whisper", "faster-whisper"]
	for cmd in standalone_commands:
		if check_whisper_installation(cmd):
			whisper_cmd = cmd
			status_label.text = "Found Whisper: " + cmd
			return
	
	status_label.text = "Error: Whisper not found. Try: pip install openai-whisper or faster-whisper"

func run_local_whisper():
	if whisper_cmd.is_empty():
		status_label.text = "Error: No Whisper installation detected"
		reset_ui()
		return
	
	status_label.text = "Running Whisper transcription..."
	execute_whisper_command(whisper_cmd)

func check_whisper_installation(command: String) -> bool:
	var output: Array = []
	var parts := command.split(" ")
	var exe := parts[0]
	var args: Array = parts.slice(1, parts.size()) if parts.size() > 1 else []
	
	# For python-based commands, test module import instead of --help to avoid encoding issues
	if command.begins_with("python"):
		if command.find("whisper") != -1:
			args = ["-c", "import whisper; print('OK')"]
		else:
			args.append("--help")
	else:
		args.append("--help")
	
	# Try to execute the command, but handle errors gracefully
	var code := -1
	var error_occurred := false
	
	# Capture any execution errors
	code = OS.execute(exe, args, output, true, false)
	
	# If execution failed completely, the command is not available
	if code == -1:
		return false
	
	# For python whisper module test, check if output contains "OK"
	if command.begins_with("python") and command.find("whisper") != -1:
		for line in output:
			if str(line).find("OK") != -1:
				return true
		return false
	
	return code == 0

func execute_whisper_command(command: String):
	var output: Array = []
	var exe: String
	var args: Array = []

	if command == "faster-whisper":
		exe = "faster-whisper"
		args = ["--model", selected_model, "--output_format", "txt", temp_audio_path]
	elif command == "whisper":
		exe = "whisper"
		args = [temp_audio_path, "--model", selected_model, "--output_format", "txt", "--output_dir", OS.get_user_data_dir()]
	elif command.begins_with("python"):
		var parts := command.split(" ")
		exe = parts[0]
		args = parts.slice(1, parts.size())
		args.append_array([temp_audio_path, "--model", selected_model, "--output_format", "txt", "--output_dir", OS.get_user_data_dir()])
	else:
		status_label.text = "Unknown whisper command"
		return

	var exit_code := OS.execute(exe, args, output, true, false)

	if exit_code == 0:
		parse_whisper_output(output, command)
	else:
		reset_ui()
		status_label.text = "Error running Whisper. Exit code: " + str(exit_code)

func parse_whisper_output(output: Array, command: String):
	var transcribed_text := ""
	var used_file := false

	if command == "whisper" or command.find("whisper") != -1 and command != "faster-whisper":
		var txt_file_path := OS.get_user_data_dir().path_join(temp_audio_path.get_file() + ".txt")
		if not FileAccess.file_exists(txt_file_path):
			txt_file_path = temp_audio_path + ".txt"
		if FileAccess.file_exists(txt_file_path):
			var f := FileAccess.open(txt_file_path, FileAccess.READ)
			transcribed_text = f.get_as_text().strip_edges()
			f.close()
			used_file = true

	if not used_file:
		for line in output:
			if line is String and line.length() > 0:
				transcribed_text += line + " "
		transcribed_text = transcribed_text.strip_edges()

	# Clean up the transcribed text to remove timestamps and warnings
	transcribed_text = clean_whisper_output(transcribed_text)

	if transcribed_text.length() > 0:
		display_text_at_mouse(transcribed_text)
		text_output.text = transcribed_text
		status_label.text = "Transcription complete!"
	else:
		status_label.text = "No speech detected"
		text_output.text = ""
	
	reset_ui()
	cleanup_temp_files()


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
	record_button.text = "Start Streaming"
	record_button.disabled = false
	is_recording = false
