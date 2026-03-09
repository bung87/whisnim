import unittest
import std/strutils
import whisper
import whisper/bindings

test "Whisper library path resolution":
  # Verify library name is correct for platform
  when defined(macosx):
    check libwhisperName == "libwhisper.dylib"
  elif defined(windows):
    check libwhisperName == "whisper.dll"
  else:
    check libwhisperName == "libwhisper.so"

test "TranscriptionConfig defaults":
  let cfg = DefaultTranscriptionConfig
  check cfg.language == "en"
  check cfg.nThreads == 4
  check cfg.beamSize == 5
  check cfg.samplingStrategy == whisper_sampling_strategy.WHISPER_SAMPLING_GREEDY

test "WhisperBuilder configuration":
  discard initWhisperBuilder()
    .useGpu(enable = true, device = 0)
    .useOpenVino(device = "GPU")
  
  # Builder just stores config - test that it compiles
  check true

test "Segment formatting":
  let seg = Segment(
    text: "Hello world",
    startMs: 12345,
    endMs: 23456
  )
  let formatted = $seg
  check "Hello world" in formatted
  check formatTimestamp(12345) == "[00:00:12.345]"

test "WAV reading errors":
  expect IOError:
    discard readWav("/nonexistent/path.wav")
