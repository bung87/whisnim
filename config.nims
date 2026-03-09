## NimScript configuration for inflow_meta
## Specifies library search paths for whisper.cpp

import std/os

# Library search path: ~/.local/lib (where nimble whisper task installs)
let homeLibDir = getHomeDir() / ".local/lib"

when defined(macosx):
  # macOS: use -L for library search path, -rpath for runtime
  switch("passL", "-L" & homeLibDir)
  switch("passL", "-Wl,-rpath," & homeLibDir)
  
  # Also check common Homebrew paths
  const brewPaths = ["/opt/homebrew/lib", "/usr/local/lib"]
  for p in brewPaths:
    if dirExists(p):
      switch("passL", "-L" & p)
      switch("passL", "-Wl,-rpath," & p)

elif defined(linux):
  switch("passL", "-L" & homeLibDir)
  switch("passL", "-Wl,-rpath," & homeLibDir)

elif defined(windows):
  # Windows looks for DLLs in PATH, no special linker flags needed
  discard

# Allow user override via environment
let customLibPath = getEnv("WHISPER_LIBRARY_PATH")
if customLibPath != "":
  let libDir = parentDir(customLibPath)
  if libDir != "":
    switch("passL", "-L" & libDir)
    when defined(macosx) or defined(linux):
      switch("passL", "-Wl,-rpath," & libDir)
