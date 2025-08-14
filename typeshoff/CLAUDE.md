# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is "Typeshoff", a Godot 4.4 speech-to-text application that captures microphone input and uses local Whisper AI to transcribe speech into text that appears at the mouse cursor position. The application was converted from using OpenAI's online Whisper API to a local installation for better privacy and performance.

## Development Environment

### Godot Version
- **Engine:** Godot 4.4
- **Config Version:** 5
- **Rendering:** GL Compatibility (for broad device support including mobile)

### Project Structure
This Godot project contains:
- `project.godot` - Main project configuration with Main.tscn as startup scene
- `Main.tscn` - Main UI scene with recording controls and model selection
- `Main.gd` - Core application logic for audio capture and Whisper integration
- `FloatingText.tscn` - Scene for displaying transcribed text at mouse cursor
- `FloatingText.gd` - Handles text positioning, dragging, and auto-cleanup
- `icon.svg` - Default project icon
- Git and editor configuration files

### Common Commands

Since this is a Godot project, development is primarily done through the Godot Editor. Key workflows include:

**Opening the Project:**
```bash
godot project.godot
```

**Running the Project:**
- Use F5 in Godot Editor, or
```bash
godot --main-scene path/to/main.tscn
```

**Exporting/Building:**
- Configure export presets in Godot Editor first
- Export via Project > Export menu or command line

### Whisper Integration Setup

**Prerequisites:** Before running the application, install Whisper:

**Option 1 - Standard Whisper (Recommended):**
```bash
pip install openai-whisper
```

**Option 2 - Faster Whisper (Better Performance):**
```bash
pip install faster-whisper
```

**Option 3 - Whisper.cpp (Most Efficient):**
- Download from: https://github.com/ggerganov/whisper.cpp
- Follow build instructions for your platform

## Development Workflow

1. **Scene Creation:** Use Godot Editor to create .tscn scene files
2. **Scripting:** Attach GDScript (.gd) or C# (.cs) files to nodes
3. **Resources:** Create .tres resource files for reusable data
4. **Assets:** Import textures, audio, and other media files

## Application Features

- **Local Speech-to-Text:** Uses local Whisper installation (no API keys needed)
- **Multiple Model Sizes:** Choose from tiny to large models based on accuracy/speed needs
- **Real-time Recording:** Captures microphone input directly in Godot
- **Floating Text Display:** Shows transcribed text at mouse cursor position

### File Organization Patterns

When the project grows, typical Godot structure includes:
- `scenes/` - Game scenes (.tscn files)
- `scripts/` - GDScript files (.gd)
- `assets/` - Textures, audio, models
- `resources/` - Godot resources (.tres files)

## Recent Development Changes

### Conversion from OpenAI API to Local Whisper

The application was originally designed to use OpenAI's Whisper API but was converted to use local Whisper installations:

**Changes Made:**
1. **Removed API Key Dependency:** Eliminated the need for OpenAI API keys
2. **Added Model Selection UI:** Dropdown to choose between Whisper model sizes (tiny to large)
3. **Local Audio Processing:** Audio files are saved temporarily and processed locally
4. **Multi-Installation Support:** Detects and works with different Whisper installations:
   - Standard `openai-whisper` package
   - `faster-whisper` for better performance
   - `whisper.cpp` for maximum efficiency
5. **Automatic Cleanup:** Temporary audio and text files are automatically removed
6. **Error Handling:** Comprehensive error handling for missing installations and processing failures

**Key Functions:**
- `save_audio_and_transcribe()` - Saves recorded audio to temp file and triggers processing
- `run_local_whisper()` - Detects available Whisper installations and selects appropriate one
- `check_whisper_installation()` - Tests if a specific Whisper command is available
- `execute_whisper_command()` - Runs the Whisper transcription with proper arguments
- `parse_whisper_output()` - Reads transcribed text from output files or command output
- `cleanup_temp_files()` - Removes temporary files after processing

### Important Notes

- The project uses UTF-8 encoding (configured in .editorconfig)
- Git is configured to ignore `.godot/` and `/android/` directories
- GL Compatibility renderer is enabled for broader platform support
- Microphone permissions may be required depending on the operating system
- Temporary files are stored in OS.get_user_data_dir() for proper permissions
