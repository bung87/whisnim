## Low-level FFI bindings for whisper.cpp
## Cross-platform, minimal, and memory-safe wrapper

# Cross-platform library name - uses base name only
# Library search paths should be specified in config.nims via --passL
const libwhisperName* = 
  when defined(macosx): "libwhisper.dylib"
  elif defined(windows): "whisper.dll"
  else: "libwhisper.so"

# Forward declarations and opaque types
type
  whisper_context* = distinct pointer
  whisper_state* = distinct pointer
  whisper_token* = cint
  
  # Callback types (function pointers)
  whisper_new_segment_callback* = proc(ctx: whisper_context; state: whisper_state; nNew: cint; userData: pointer) {.cdecl.}
  whisper_progress_callback* = proc(ctx: whisper_context; state: whisper_state; progress: cint; userData: pointer) {.cdecl.}
  whisper_encoder_begin_callback* = proc(ctx: whisper_context; state: whisper_state; userData: pointer): bool {.cdecl.}
  whisper_logits_filter_callback* = proc(ctx: whisper_context; state: whisper_state; tokens: ptr whisper_token; probs: ptr cfloat; nTokens: cint; userData: pointer) {.cdecl.}
  ggml_abort_callback* = proc(userData: pointer): bool {.cdecl.}
  
  # Log callback for controlling output
  ggml_log_level* {.size: sizeof(cint).} = enum
    GGML_LOG_LEVEL_NONE  = 0
    GGML_LOG_LEVEL_DEBUG = 1
    GGML_LOG_LEVEL_INFO  = 2
    GGML_LOG_LEVEL_WARN  = 3
    GGML_LOG_LEVEL_ERROR = 4
    GGML_LOG_LEVEL_CONT  = 5
  ggml_log_callback* = proc(level: ggml_log_level; text: cstring; userData: pointer) {.cdecl.}
  
  # Grammar element (opaque)
  whisper_grammar_element* {.incompleteStruct.} = object

# Enums - MUST match C enum size (int = 4 bytes)
type
  whisper_sampling_strategy* {.size: sizeof(cint).} = enum
    WHISPER_SAMPLING_GREEDY = 0
    WHISPER_SAMPLING_BEAM_SEARCH = 1

type
  whisper_alignment_heads_preset* {.size: sizeof(cint).} = enum
    WHISPER_AHEADS_NONE
    WHISPER_AHEADS_N_TOP_MOST
    WHISPER_AHEADS_CUSTOM
    WHISPER_AHEADS_TINY_EN
    WHISPER_AHEADS_TINY
    WHISPER_AHEADS_BASE_EN
    WHISPER_AHEADS_BASE
    WHISPER_AHEADS_SMALL_EN
    WHISPER_AHEADS_SMALL
    WHISPER_AHEADS_MEDIUM_EN
    WHISPER_AHEADS_MEDIUM
    WHISPER_AHEADS_LARGE_V1
    WHISPER_AHEADS_LARGE_V2
    WHISPER_AHEADS_LARGE_V3
    WHISPER_AHEADS_LARGE_V3_TURBO

type
  whisper_ahead* {.bycopy.} = object
    n_text_layer*: cint
    n_head*: cint
    
  whisper_aheads* {.bycopy.} = object
    n_heads*: csize_t
    heads*: ptr whisper_ahead
  
  whisper_greedy_params* {.bycopy.} = object
    best_of*: cint
    
  whisper_beam_search_params* {.bycopy.} = object
    beam_size*: cint
    patience*: cfloat
  
  whisper_context_params* {.bycopy.} = object
    use_gpu*: bool
    flash_attn*: bool
    gpu_device*: cint
    # DTW token timestamps (EXPERIMENTAL)
    dtw_token_timestamps*: bool
    dtw_aheads_preset*: whisper_alignment_heads_preset
    dtw_n_top*: cint
    dtw_aheads*: whisper_aheads
    dtw_mem_size*: csize_t
  
  whisper_full_params* {.bycopy.} = object
    strategy*: whisper_sampling_strategy
    n_threads*: cint
    n_max_text_ctx*: cint
    offset_ms*: cint
    duration_ms*: cint
    translate*: bool
    no_context*: bool
    no_timestamps*: bool
    single_segment*: bool
    print_special*: bool
    print_progress*: bool
    print_realtime*: bool
    print_timestamps*: bool
    # Token-level timestamps
    token_timestamps*: bool
    thold_pt*: cfloat
    thold_ptsum*: cfloat
    max_len*: cint
    split_on_word*: bool
    max_tokens*: cint
    # Speed-up techniques
    debug_mode*: bool
    audio_ctx*: cint
    # TDRZ
    tdrz_enable*: bool
    # Regex suppression
    suppress_regex*: cstring
    # Initial prompt
    initial_prompt*: cstring
    carry_initial_prompt*: bool
    prompt_tokens*: ptr whisper_token
    prompt_n_tokens*: cint
    # Language
    language*: cstring
    detect_language*: bool
    # Decoding
    suppress_blank*: bool
    suppress_nst*: bool  # non-speech tokens
    temperature*: cfloat
    max_initial_ts*: cfloat
    length_penalty*: cfloat
    # Fallback
    temperature_inc*: cfloat
    entropy_thold*: cfloat
    logprob_thold*: cfloat
    no_speech_thold*: cfloat
    # Strategy-specific params
    greedy*: whisper_greedy_params
    beam_search*: whisper_beam_search_params
    # Callbacks
    new_segment_callback*: whisper_new_segment_callback
    new_segment_callback_user_data*: pointer
    progress_callback*: whisper_progress_callback
    progress_callback_user_data*: pointer
    encoder_begin_callback*: whisper_encoder_begin_callback
    encoder_begin_callback_user_data*: pointer
    abort_callback*: ggml_abort_callback
    abort_callback_user_data*: pointer
    logits_filter_callback*: whisper_logits_filter_callback
    logits_filter_callback_user_data*: pointer
    # Grammar
    grammar_rules*: ptr ptr whisper_grammar_element
    n_grammar_rules*: csize_t
    i_start_rule*: csize_t
    grammar_penalty*: cfloat
    # VAD
    vad*: bool
    vad_thold_pt*: cfloat
    vad_freq_thold*: cfloat

# Core functions
proc whisper_init_from_file_with_params*(path: cstring; params: whisper_context_params): whisper_context {.cdecl, dynlib: libwhisperName, importc.}
proc whisper_init_from_buffer_with_params*(buf: pointer; size: csize_t; params: whisper_context_params): whisper_context {.cdecl, dynlib: libwhisperName, importc.}
proc whisper_free*(ctx: whisper_context) {.cdecl, dynlib: libwhisperName, importc.}
proc whisper_ctx_init_openvino_encoder*(ctx: whisper_context; model: cstring; device: cstring; cache: cstring): cint {.cdecl, dynlib: libwhisperName, importc.}

# Logging control
proc whisper_log_set*(logCallback: ggml_log_callback; userData: pointer) {.cdecl, dynlib: libwhisperName, importc.}

# Parameters - by ref versions (safer, avoids struct size mismatches)
proc whisper_context_default_params*(): whisper_context_params {.cdecl, dynlib: libwhisperName, importc.}
proc whisper_full_default_params_by_ref*(strategy: whisper_sampling_strategy): ptr whisper_full_params {.cdecl, dynlib: libwhisperName, importc: "whisper_full_default_params_by_ref".}

# Inference
proc whisper_full*(ctx: whisper_context; params: whisper_full_params; samples: ptr cfloat; n: cint): cint {.cdecl, dynlib: libwhisperName, importc.}

# Wrapper that takes params by pointer (safer)
proc whisper_full_ptr*(ctx: whisper_context; params: ptr whisper_full_params; samples: ptr cfloat; n: cint): cint =
  # Dereference the pointer to pass by value
  whisper_full(ctx, params[], samples, n)
proc whisper_full_n_segments*(ctx: whisper_context): cint {.cdecl, dynlib: libwhisperName, importc.}
proc whisper_full_get_segment_text*(ctx: whisper_context; i: cint): cstring {.cdecl, dynlib: libwhisperName, importc.}
proc whisper_full_get_segment_t0*(ctx: whisper_context; i: cint): int64 {.cdecl, dynlib: libwhisperName, importc.}
proc whisper_full_get_segment_t1*(ctx: whisper_context; i: cint): int64 {.cdecl, dynlib: libwhisperName, importc.}

# Language
proc whisper_lang_id*(lang: cstring): cint {.cdecl, dynlib: libwhisperName, importc.}
proc whisper_is_multilingual*(ctx: whisper_context): bool {.cdecl, dynlib: libwhisperName, importc.}

# Helpers
proc isNil*(ctx: whisper_context): bool = ctx.pointer.isNil
