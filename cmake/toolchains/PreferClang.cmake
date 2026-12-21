# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

# Toolchain file used by the Linux presets: prefer clang, fall back to the
# system default compiler (usually gcc) when clang is not installed.
#
# An explicit choice always wins and disables the lookup entirely:
#   - CMAKE_C_COMPILER / CMAKE_CXX_COMPILER (e.g. cacheVariables in CMakeUserPresets.json)
#   - the CC / CXX environment variables
#
# Changing the compiler of an existing build tree needs a fresh configure
# (delete the build dir or use "CMake: Delete Cache and Reconfigure").

if(CMAKE_C_COMPILER OR CMAKE_CXX_COMPILER OR DEFINED ENV{CC} OR DEFINED ENV{CXX})
  return()
endif()

find_program(PREFER_CLANG_C   NAMES clang)
find_program(PREFER_CLANG_CXX NAMES clang++)

# Only switch if both are there, so C and C++ never end up on different compilers.
if(PREFER_CLANG_C AND PREFER_CLANG_CXX)
  set(CMAKE_C_COMPILER   "${PREFER_CLANG_C}")
  set(CMAKE_CXX_COMPILER "${PREFER_CLANG_CXX}")
endif()
