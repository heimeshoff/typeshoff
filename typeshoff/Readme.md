Installation Plan for Whisper
 Step 1: Install Python 3.13
 - Download from python.org
 - Install with "Add to PATH" option checked
 - Verify with python --version

 Step 2: Install OpenAI Whisper
 - Run pip install openai-whisper
 - Verify with whisper --help

 Step 3: Install FFmpeg
 - Use winget, chocolatey, or manual installation
 - Add to PATH if needed     
 - Verify with ffmpeg -version
   
 Step 4: Test with Godot Project
 - Run your Typeshoff application
 - Test recording and transcription
 - Verify no more "Could not create child process" errors

 This approach avoids the Python 3.14 compatibility issues and provides the most straightforward installation
 path.
