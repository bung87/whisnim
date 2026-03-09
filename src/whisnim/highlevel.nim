## High-level, memory-safe wrapper for whisper.cpp

import std/[strformat, strutils]
import bindings

export bindings.whisper_context_params, bindings.whisper_full_params
export bindings.whisper_sampling_strategy

type
  WhisperError* = object of CatchableError
  WhisperModelError* = object of WhisperError
  WhisperInferenceError* = object of WhisperError
  
  Whisper* = object
    ctx: whisper_context
    
  WhisperBuilder* = object
    useGpu: bool
    gpuDevice: int
    enableOpenVino: bool
    openVinoDevice: string
    
  TranscriptionConfig* = object
    language*: string
    translate*: bool
    nThreads*: int
    samplingStrategy*: whisper_sampling_strategy
    beamSize*: int
    bestOf*: int
    suppressNonSpeech*: bool
    temperature*: float32
    maxContext*: int
    offsetMs*: int
    durationMs*: int
    
  Segment* = object
    text*: string
    startMs*: int64
    endMs*: int64
    
  TranscriptionResult* = object
    segments*: seq[Segment]
    language*: string
    durationMs*: int

const
  DefaultTranscriptionConfig* = TranscriptionConfig(
    language: "en",
    translate: false,
    nThreads: 4,
    samplingStrategy: WHISPER_SAMPLING_GREEDY,
    beamSize: 5,
    bestOf: 5,
    suppressNonSpeech: true,
    temperature: 0.0f,
    maxContext: -1,
    offsetMs: 0,
    durationMs: 0
  )

# Prevent implicit copying of Whisper context (it's a heavy resource)
proc `=copy`*(dest: var Whisper; src: Whisper) {.error: "Whisper context cannot be copied".}
proc `=dup`*(src: Whisper): Whisper {.error: "Whisper context cannot be duplicated".}

proc `=destroy`*(w: Whisper) =
  if not w.ctx.isNil:
    whisper_free(w.ctx)

# Builder pattern for configuration
proc initWhisperBuilder*(): WhisperBuilder =
  result.useGpu = true
  result.gpuDevice = 0
  result.enableOpenVino = false
  result.openVinoDevice = "CPU"

proc useGpu*(b: WhisperBuilder; enable: bool = true; device: int = 0): WhisperBuilder =
  result = b
  result.useGpu = enable
  result.gpuDevice = device

proc useOpenVino*(b: WhisperBuilder; device: string = "CPU"): WhisperBuilder =
  result = b
  result.enableOpenVino = true
  result.openVinoDevice = device

proc build*(b: WhisperBuilder; modelPath: string): Whisper =
  var params = whisper_context_default_params()
  params.use_gpu = b.useGpu
  params.gpu_device = b.gpuDevice.cint
  
  result.ctx = whisper_init_from_file_with_params(modelPath.cstring, params)
  if result.ctx.isNil:
    raise newException(WhisperModelError, &"Failed to load model from: {modelPath}")
  
  if b.enableOpenVino:
    discard whisper_ctx_init_openvino_encoder(result.ctx, nil, b.openVinoDevice.cstring, nil)

proc loadWhisper*(modelPath: string; useGpu: bool = true): Whisper =
  ## Load a whisper model from file with default settings
  initWhisperBuilder().useGpu(enable = useGpu).build(modelPath)

proc loadWhisper*(modelBuffer: openArray[byte]; useGpu: bool = true): Whisper =
  ## Load a whisper model from memory buffer
  var params = whisper_context_default_params()
  params.use_gpu = useGpu
  
  result.ctx = whisper_init_from_buffer_with_params(
    unsafeAddr modelBuffer[0], 
    modelBuffer.len.csize_t, 
    params
  )
  if result.ctx.isNil:
    raise newException(WhisperModelError, "Failed to load model from buffer")

proc initFullParams(config: TranscriptionConfig): ptr whisper_full_params =
  result = whisper_full_default_params_by_ref(config.samplingStrategy)
  result.n_threads = config.nThreads.cint
  result.n_max_text_ctx = config.maxContext.cint
  result.offset_ms = config.offsetMs.cint
  result.duration_ms = config.durationMs.cint
  result.translate = config.translate
  result.language = config.language.cstring
  result.suppress_nst = config.suppressNonSpeech
  result.temperature = config.temperature.cfloat
  result.greedy.best_of = config.bestOf.cint
  result.beam_search.beam_size = config.beamSize.cint

proc validate(ctx: whisper_context; config: TranscriptionConfig) =
  if config.language != "auto" and whisper_lang_id(config.language.cstring) == -1:
    raise newException(WhisperInferenceError, &"Unknown language: {config.language}")
  if config.language != "en" and not whisper_is_multilingual(ctx):
    raise newException(WhisperInferenceError, "Model is not multilingual but non-English language requested")

proc transcribe*(w: Whisper; samples: openArray[float32]; config = DefaultTranscriptionConfig): TranscriptionResult =
  ## Transcribe audio samples (16kHz, mono, float32)
  if samples.len == 0:
    return
  
  w.ctx.validate(config)
  
  var params = initFullParams(config)
  let nSamples = samples.len.cint
  
  # Use pointer version to avoid struct size mismatch issues
  when cfloat is float32:
    if whisper_full_ptr(w.ctx, params, unsafeAddr samples[0], nSamples) != 0:
      raise newException(WhisperInferenceError, "Transcription failed")
  else:
    # Convert if needed
    var csamples = newSeq[cfloat](samples.len)
    for i in 0..<samples.len:
      csamples[i] = samples[i].cfloat
    if whisper_full_ptr(w.ctx, params, addr csamples[0], nSamples) != 0:
      raise newException(WhisperInferenceError, "Transcription failed")
  
  let nSegments = whisper_full_n_segments(w.ctx)
  result.segments = newSeq[Segment](nSegments)
  result.language = config.language
  
  for i in 0..<nSegments:
    let text = whisper_full_get_segment_text(w.ctx, i.cint)
    result.segments[i] = Segment(
      text: if text.isNil: "" else: $text,
      startMs: whisper_full_get_segment_t0(w.ctx, i.cint),
      endMs: whisper_full_get_segment_t1(w.ctx, i.cint)
    )

proc transcribeToText*(w: Whisper; samples: openArray[float32]; config = DefaultTranscriptionConfig): string =
  ## Transcribe audio and return plain text (concatenated segments)
  let res = w.transcribe(samples, config)
  for seg in res.segments:
    result.add(seg.text)
  result.strip()

proc formatTimestamp*(ms: int64): string =
  ## Format milliseconds as [HH:MM:SS.mmm]
  let totalSec = ms div 1000
  let hours = totalSec div 3600
  let mins = (totalSec mod 3600) div 60
  let secs = totalSec mod 60
  let millis = ms mod 1000
  result = &"[{hours:02d}:{mins:02d}:{secs:02d}.{millis:03d}]"

proc `$`*(seg: Segment): string =
  &"{formatTimestamp(seg.startMs)} {seg.text}"

proc `$`*(res: TranscriptionResult): string =
  result = &"Language: {res.language}\n"
  for seg in res.segments:
    result.add($seg & "\n")
