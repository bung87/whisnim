## Audio I/O utilities for whisper.cpp
## Optimized for 16kHz mono 16-bit PCM WAV files

import std/[streams, strformat]

type
  WavError* = object of CatchableError
  WavFormatError* = object of WavError

template check(cond: bool; msg: string) =
  if not cond:
    raise newException(WavFormatError, msg)

const
  TargetSampleRate* = 16000
  TargetChannels* = 1
  TargetBitsPerSample* = 16

proc readLE16(s: Stream): int16 =
  ## Read little-endian int16
  let b0 = s.readUint8().int16
  let b1 = s.readUint8().int16
  result = b0 or (b1 shl 8)

proc readLE32(s: Stream): uint32 =
  ## Read little-endian uint32
  let b0 = s.readUint8().uint32
  let b1 = s.readUint8().uint32
  let b2 = s.readUint8().uint32
  let b3 = s.readUint8().uint32
  result = b0 or (b1 shl 8) or (b2 shl 16) or (b3 shl 24)

proc readLE16u(s: Stream): uint16 =
  ## Read little-endian uint16
  let b0 = s.readUint8().uint16
  let b1 = s.readUint8().uint16
  result = b0 or (b1 shl 8)

proc readWav*(path: string): seq[float32] {.raises: [WavError, IOError, OSError].} =
  ## Read a WAV file and convert to 16kHz mono float32 samples
  ## Optimized: minimal allocations, direct conversion
  
  let fs = newFileStream(path, fmRead)
  if fs.isNil:
    raise newException(IOError, &"Cannot open file: {path}")
  defer: fs.close()
  
  # RIFF header
  var riff: array[4, char]
  if fs.readData(addr riff[0], 4) != 4:
    raise newException(WavFormatError, "Incomplete RIFF header")
  check(riff == ['R', 'I', 'F', 'F'], "Not a RIFF file")
  
  discard readLE32(fs)  # File size (ignore)
  
  var wave: array[4, char]
  if fs.readData(addr wave[0], 4) != 4:
    raise newException(WavFormatError, "Incomplete WAVE header")
  check(wave == ['W', 'A', 'V', 'E'], "Not a WAVE file")
  
  # Find 'fmt ' chunk
  var chunkId: array[4, char]
  var fmtFound = false
  var numChannels, sampleRate, bitsPerSample: uint32
  var blockAlign: uint16
  
  while not fmtFound and not fs.atEnd():
    if fs.readData(addr chunkId[0], 4) != 4:
      break
    let chunkSize = readLE32(fs)
    
    if chunkId == ['f', 'm', 't', ' ']:
      let audioFormat = readLE16u(fs)
      check(audioFormat == 1, "Only PCM format supported")
      
      numChannels = readLE16u(fs).uint32
      sampleRate = readLE32(fs)
      discard readLE32(fs)  # byteRate
      blockAlign = readLE16u(fs)
      bitsPerSample = readLE16u(fs).uint32
      
      # Skip any extra fmt bytes
      let extraBytes = chunkSize.int - 16
      if extraBytes > 0:
        fs.setPosition(fs.getPosition() + extraBytes)
      fmtFound = true
    else:
      # Skip non-fmt chunk
      fs.setPosition(fs.getPosition() + chunkSize.int)
  
  check(fmtFound, "No fmt chunk found")
  check(numChannels == 1 or numChannels == 2, "Only mono or stereo supported")
  check(bitsPerSample == 16, "Only 16-bit samples supported")
  
  # Find 'data' chunk
  var dataFound = false
  var dataSize: uint32
  
  while not dataFound and not fs.atEnd():
    if fs.readData(addr chunkId[0], 4) != 4:
      break
    let chunkSize = readLE32(fs)
    
    if chunkId == ['d', 'a', 't', 'a']:
      dataSize = chunkSize
      dataFound = true
      break
    else:
      fs.setPosition(fs.getPosition() + chunkSize.int)
  
  check(dataFound, "No data chunk found")
  
  # Validate parameters
  check(sampleRate == TargetSampleRate.uint32, 
    &"Sample rate must be {TargetSampleRate} Hz, got {sampleRate}")
  
  # Calculate number of samples
  let bytesPerSample = bitsPerSample div 8
  let totalSamples = (dataSize.int div bytesPerSample.int) div numChannels.int
  
  # Pre-allocate result (avoids reallocations)
  result = newSeq[float32](totalSamples)
  
  # Read and convert data in one pass
  # Optimization: use multiplication instead of division
  const scale = 1.0'f32 / 32768.0'f32
  
  if numChannels == 1:
    # Mono: direct read and convert
    for i in 0..<totalSamples:
      let sample = readLE16(fs)
      result[i] = sample.float32 * scale
  else:
    # Stereo: convert to mono by averaging channels
    for i in 0..<totalSamples:
      let left = readLE16(fs).float32
      let right = readLE16(fs).float32
      result[i] = (left + right) * 0.5'f32 * scale

proc resample*(input: openArray[float32]; fromRate, toRate: int): seq[float32] =
  ## Simple linear resampling (for non-16kHz sources)
  ## Note: For production, use a proper resampling library like libsamplerate
  if fromRate == toRate:
    return @input
  
  let ratio = toRate.float64 / fromRate.float64
  let outLen = (input.len.float64 * ratio).int
  result = newSeq[float32](outLen)
  
  for i in 0..<outLen:
    let srcPos = i.float64 / ratio
    let srcIdx = srcPos.int
    let frac = srcPos - srcIdx.float64
    
    if srcIdx >= input.len - 1:
      result[i] = input[^1]
    else:
      let a = input[srcIdx].float64
      let b = input[srcIdx + 1].float64
      result[i] = (a + (b - a) * frac).float32
