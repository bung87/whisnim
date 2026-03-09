import whisnim

import std/os

proc dummyLogCallback(level: ggml_log_level; text: cstring; userData: pointer) {.cdecl.} =
  ## Dummy callback to suppress whisper.cpp log output
  discard

proc transcribeAudio*(audioPath, modelPath: string; language = "zh"): string =
  ## Transcribe audio file to text using Whisper
  ##
  ## Parameters:
  ##   audioPath: Path to the audio file (WAV format, 16-bit PCM, 16kHz)
  ##   modelPath: Path to the Whisper model file
  ##   language: Language code (e.g., "en", "zh", "ja")
  ##
  ## Returns:
  ##   Transcribed text

  if not fileExists(audioPath):
    raise newException(IOError, "Audio file not found: " & audioPath)

  if not fileExists(modelPath):
    raise newException(IOError, "Model file not found: " & modelPath)

  # Disable whisper.cpp logging
  whisper_log_set(dummyLogCallback, nil)
  # Load model with GPU enabled
  let w = loadWhisper(modelPath, useGpu = true)

  # Read audio samples
  let samples = readWav(audioPath)

  # Configure transcription
  var config = DefaultTranscriptionConfig
  config.language = language
  config.translate = false

  # Transcribe
  result = w.transcribeToText(samples, config)

when isMainModule:
  echo "=== ASR Demo ==="
  echo ""

  if paramCount() < 1:
    echo "Usage: ./asr_demo <audio_file.wav> [language]"
    echo ""
    echo "Examples:"
    echo "  ./asr_demo samples/jfk.wav en"
    echo "  ./asr_demo samples/chinese.wav zh"
    echo ""
    echo "Note: Audio file must be in WAV format, 16-bit PCM, 16kHz sample rate"
    quit(1)

  let audioFile = paramStr(1)
  let language = if paramCount() >= 2: paramStr(2) else: "en"
  let modelFile = "models/ggml-small.bin"

  echo "Audio file: ", audioFile
  echo "Language: ", language
  echo "Model file: ", modelFile
  echo ""

  try:
    echo "Transcribing..."
    let text = transcribeAudio(audioFile, modelFile, language)
    echo ""
    echo "=== Transcription Result ==="
    echo text
  except Exception as e:
    echo "Error: ", e.msg
    quit(1)
