# Package

version       = "0.1.0"
author        = "bung"
description   = "A new awesome nimble package"
license       = "MIT"
srcDir        = "src"


# Dependencies

requires "nim >= 2.2.4"


import os

# whisper.cpp build hook - runs after nimble install
after install:
  echo "Building whisper.cpp..."
  exec "nimble whisper"

# whisper.cpp build task
task whisper, "Download, build and install whisper.cpp":


  proc getInstallPrefix(): string =
    ## Get installation prefix from environment or default
    var result = getEnv("WHISPER_INSTALL_PREFIX")
    if result == "":
      # Use $HOME/.local as default
      let home = getEnv("HOME")
      if home != "":
        result = home / ".local"
      else:
        let userprofile = getEnv("USERPROFILE")
        if userprofile != "":
          result = userprofile / ".local"
        else:
          result = ".local"
    return result

  proc getLibName(): string =
    ## Get library name based on platform
    when defined(macosx):
      return "libwhisper.dylib"
    elif defined(windows):
      return "whisper.dll"
    else:
      return "libwhisper.so"

  const
    WhisperRepo = "https://github.com/ggml-org/whisper.cpp"
    WhisperCommit = "30c5194c9691e4e9a98b3dea9f19727397d3f46e"  # Pinned commit hash

  let
    WhisperDir = getTempDir() / "whisnim" / "whispercpp"
    WhisperBuildDir = WhisperDir / "build"

  # Check dependencies
  when defined(windows):
    var (_, exitCode) = gorgeEx("where git > NUL 2>&1")
    if exitCode != 0:
      echo "Error: Git not found"
      quit(1)
    (_, exitCode) = gorgeEx("where cmake > NUL 2>&1")
    if exitCode != 0:
      echo "Error: CMake not found"
      quit(1)
  else:
    var (_, exitCode) = gorgeEx("which git > /dev/null 2>&1")
    if exitCode != 0:
      echo "Error: Git not found"
      quit(1)
    (_, exitCode) = gorgeEx("which cmake > /dev/null 2>&1")
    if exitCode != 0:
      echo "Error: CMake not found"
      quit(1)

  # Get install prefix
  let prefix = getInstallPrefix()
  echo "Install prefix: " & prefix

  # Clone whisper.cpp
  if fileExists(WhisperDir / "CMakeLists.txt"):
    echo "whisper.cpp already cloned"
  else:
    echo "Cloning whisper.cpp..."
    if dirExists(WhisperDir):
      rmDir(WhisperDir)
    mkDir(getTempDir() / "whisnim")
    # Clone and checkout pinned commit
    let cloneCmd = "git clone " & WhisperRepo & " " & WhisperDir
    var (output, exitCode) = gorgeEx(cloneCmd)
    if exitCode != 0:
      echo output
      quit(output)
    let checkoutCmd = "cd " & WhisperDir & " && git checkout " & WhisperCommit
    (output, exitCode) = gorgeEx(checkoutCmd)
    if exitCode != 0:
      echo output
      quit(output)
    if not fileExists(WhisperDir / "CMakeLists.txt"):
      echo "Error: Clone failed"
      quit(1)
    echo "Cloned successfully (commit: " & WhisperCommit[0..7] & "...)"

  # Build whisper.cpp
  let buildPath = WhisperBuildDir
  mkDir(buildPath)

  let libName = getLibName()
  let libPath = buildPath / "src" / libName
  if fileExists(libPath):
    echo "Library already built"
  else:
    echo "Building whisper.cpp..."

    var cmakeCmd = "cmake -S " & WhisperDir & " -B " & buildPath &
                   " -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=ON" &
                   " -DCMAKE_MACOSX_RPATH=OFF"
    when defined(macosx):
      cmakeCmd.add(" -DWHISPER_METAL=ON")
      echo "  Metal: enabled"

    var (output, exitCode) = gorgeEx(cmakeCmd)
    echo output
    if exitCode != 0:
      quit(output)

    let buildCmd = "cmake --build " & buildPath & " --config Release -j"
    (output, exitCode) = gorgeEx(buildCmd)
    echo output
    if exitCode != 0:
      quit(output)

    if not fileExists(libPath):
      echo "Error: Library not found at " & libPath
      quit(1)

    echo "Build successful"

  # Install whisper.cpp
  let libDir = prefix / "lib"
  let includeDir = prefix / "include"

  let srcLib = WhisperBuildDir / "src" / libName
  let destLib = libDir / libName
  let srcHeader = WhisperDir / "include" / "whisper.h"
  let destHeader = includeDir / "whisper.h"

  if fileExists(destLib) and fileExists(destHeader):
    echo "whisper.cpp already installed"
    return

  mkDir(libDir)
  mkDir(includeDir)

  cpFile(srcLib, destLib)
  cpFile(srcHeader, destHeader)

  echo "Installed: " & destLib
  echo "Installed: " & destHeader

  # Install ggml libraries
  let ggmlExt = when defined(macosx): ".dylib" 
                elif defined(windows): ".dll" 
                else: ".so"
  let ggmlLibs = [
    "libggml" & ggmlExt,
    "libggml-base" & ggmlExt,
    "libggml-cpu" & ggmlExt,
    "libggml-blas" & ggmlExt,
    "libggml-metal" & ggmlExt
  ]
  for lib in ggmlLibs:
    let srcGgl = WhisperBuildDir / "ggml" / "src" / lib
    let destGgl = libDir / lib
    if fileExists(srcGgl):
      cpFile(srcGgl, destGgl)
      echo "Installed: " & destGgl
