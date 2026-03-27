# Whisnim

High-level Nim bindings for [whisper.cpp](https://github.com/ggml-org/whisper.cpp) - Fast, memory-efficient Automatic Speech Recognition (ASR).

## Features

- **Simple API** - High-level interface with builder pattern for configuration
- **Memory Safe** - RAII-style resource management with destructors
- **Cross Platform** - macOS (Metal), Linux, Windows
- **GPU Acceleration** - Metal on macOS, CUDA/OpenCL support via whisper.cpp
- **WAV Support** - Built-in WAV file reading with automatic resampling

## Installation

### Prerequisites

- Nim 2.0.0+
- Git
- CMake
- C++ compiler

### Install Library

```bash
nimble install whisnim
```

### Build whisper.cpp

The native library must be built separately:

```bash
nimble whisper
```

This downloads and builds whisper.cpp, installing libraries to `~/.local/lib`.

**Custom install location:**
```bash
WHISPER_INSTALL_PREFIX=/usr/local nimble whisper
```

## Quick Start

```nim
import whisnim

# Load model (GPU enabled by default)
let w = loadWhisper("models/ggml-small.bin")

# Read WAV file (16kHz, 16-bit PCM)
let samples = readWav("audio.wav")

# Transcribe
let text = w.transcribeToText(samples)
echo text
```

## API Reference

### Loading Models

```nim
# Simple loading with GPU
let w = loadWhisper("model.bin", useGpu = true)

# Builder pattern for advanced options
let w = initWhisperBuilder()
  .useGpu(enable = true, device = 0)
  .build("model.bin")
```

### Transcription

```nim
# Transcribe with default config
let text = w.transcribeToText(samples)

# Custom configuration
var config = DefaultTranscriptionConfig
config.language = "zh"      # Language code ("auto" for detection)
config.translate = false    # Translate to English
config.nThreads = 4         # Parallel threads

let result = w.transcribe(samples, config)

# Access segments with timestamps
for seg in result.segments:
  echo seg.startMs, " -> ", seg.endMs, ": ", seg.text
```

### Audio Utilities

```nim
# Read WAV file (validates format)
let samples = readWav("audio.wav")

# Resample if needed
let resampled = resample(samples, srcRate = 44100, dstRate = 16000)
```

## Audio Format

whisper.cpp requires specific WAV format:

| Parameter | Required |
|-----------|----------|
| Sample Rate | 16 kHz |
| Channels | Mono (1) |
| Bit Depth | 16-bit PCM |
| Format | Uncompressed PCM |

**Convert with ffmpeg:**
```bash
ffmpeg -i input.mp3 -ar 16000 -ac 1 -c:a pcm_s16le output.wav
```

## Demo

```bash
# Build demo
nim c -d:release demos/asr_demo.nim

# Run
demos/asr_demo samples/jfk.wav en
```

## License

MIT
