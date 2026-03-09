
## High-level Nim bindings for whisper.cpp
## 
## Example usage:
##   
##   import whisper
##   
##   let w = loadWhisper("model.bin")
##   let samples = readWav("audio.wav")
##   let text = w.transcribeToText(samples)
##   echo text

import whisnim/[bindings, highlevel, utils]

# Core types
export Whisper, WhisperError, WhisperModelError, WhisperInferenceError
export TranscriptionConfig, TranscriptionResult, Segment
export DefaultTranscriptionConfig

# Configuration builder
export WhisperBuilder, initWhisperBuilder, useGpu, useOpenVino, build

# Model loading
export loadWhisper

# Transcription
export transcribe, transcribeToText

# Utilities
export readWav, resample
export formatTimestamp, `$`
export TargetSampleRate, TargetChannels, TargetBitsPerSample

# Low-level bindings (for advanced users)
export bindings.whisper_context_params, bindings.whisper_full_params
export bindings.whisper_sampling_strategy
export bindings.whisper_log_set
export bindings.ggml_log_level
