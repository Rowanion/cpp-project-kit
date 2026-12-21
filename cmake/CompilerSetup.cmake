# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

# Compiler setup. Flags are not set globally; targets opt in by linking these INTERFACE targets:
#
#   proj::options    language standard, platform defines, debug info
#   proj::warnings   warning level (PROJ_WARNINGS_AS_ERRORS turns them into errors)
#
# Also: ccache/sccache as compiler launcher when installed (PROJ_COMPILER_CACHE), and sanitizers
# (PROJ_SANITIZERS, see the *-asan presets).
#
#   proj_setup_compiler()                             call once, after proj_setup_project()
#   target_link_libraries(<t> PRIVATE proj::options proj::warnings)

include_guard(GLOBAL)

option(PROJ_WARNINGS_AS_ERRORS "Treat compiler warnings as errors (meant for CI)." OFF)
option(PROJ_COMPILER_CACHE "Use ccache or sccache for compiling, if installed." ON)
set(PROJ_SANITIZERS "" CACHE STRING "Sanitizers to build with, e.g. address;undefined (empty: none).")

# A macro, so that the CMAKE_* defaults below apply to every target in the project.
macro(proj_setup_compiler)
    set(CMAKE_CXX_STANDARD ${PROJ_CXX_STANDARD})
    set(CMAKE_CXX_STANDARD_REQUIRED ON)
    set(CMAKE_CXX_EXTENSIONS OFF)                  # -std=c++20, not gnu++20
    set(CMAKE_CXX_VISIBILITY_PRESET hidden)        # shared libraries export only what they mark
    set(CMAKE_VISIBILITY_INLINES_HIDDEN ON)

    # Compiler cache: rebuilds after a clean, a branch switch or in a fresh build folder reuse
    # earlier results. An explicitly set CMAKE_CXX_COMPILER_LAUNCHER wins.
    if(PROJ_COMPILER_CACHE AND NOT CMAKE_CXX_COMPILER_LAUNCHER)
        find_program(PROJ_COMPILER_CACHE_PROGRAM NAMES ccache sccache)
        mark_as_advanced(PROJ_COMPILER_CACHE_PROGRAM)
        if(PROJ_COMPILER_CACHE_PROGRAM AND CMAKE_GENERATOR MATCHES "Visual Studio")
            message(STATUS "Compiler cache: not supported by the Visual Studio generator, use windows-ninja")
        elseif(PROJ_COMPILER_CACHE_PROGRAM)
            set(CMAKE_C_COMPILER_LAUNCHER "${PROJ_COMPILER_CACHE_PROGRAM}")
            set(CMAKE_CXX_COMPILER_LAUNCHER "${PROJ_COMPILER_CACHE_PROGRAM}")
            if(MSVC)
                # Debug info inside the object files (/Z7): the caches cannot handle the shared
                # PDB file that /Zi writes.
                set(CMAKE_MSVC_DEBUG_INFORMATION_FORMAT "$<$<CONFIG:Debug,RelWithDebInfo>:Embedded>")
            endif()
            message(STATUS "Compiler cache: ${PROJ_COMPILER_CACHE_PROGRAM}")
        endif()
    endif()

    # --- proj::options -----------------------------------------------------------------------
    add_library(proj_options INTERFACE)
    add_library(proj::options ALIAS proj_options)

    if(WIN32)
        # Keep windows.h from defining min/max macros and from pulling in rarely used headers.
        target_compile_definitions(proj_options INTERFACE NOMINMAX WIN32_LEAN_AND_MEAN)
    endif()

    if(MSVC)   # MSVC and clang-cl
        target_compile_options(proj_options INTERFACE
            /utf-8                                   # sources are UTF-8 (see .editorconfig)
            $<$<CXX_COMPILER_ID:MSVC>:/MP /Zc:inline>)
    else()     # gcc and clang
        # Full debug info for types defined in other libraries (Qt classes etc.). By default
        # clang and gcc only describe a class in the binary that holds its vtable; distribution
        # Qt libraries carry no debug info, so debuggers would show Qt objects as incomplete
        # types. MSVC always puts full types into the PDB.
        target_compile_options(proj_options INTERFACE
            $<$<AND:$<CXX_COMPILER_ID:Clang>,$<CONFIG:Debug,RelWithDebInfo>>:-fstandalone-debug>
            $<$<AND:$<CXX_COMPILER_ID:GNU>,$<CONFIG:Debug,RelWithDebInfo>>:-femit-class-debug-always>
            $<$<CXX_COMPILER_ID:Clang>:-Qunused-arguments>)
    endif()

    # Sanitizers for targets linking proj::options, e.g. PROJ_SANITIZERS="address;undefined"
    # (see the *-asan presets). MSVC supports only "address".
    if(PROJ_SANITIZERS)
        if(MSVC)
            if(NOT PROJ_SANITIZERS STREQUAL "address")
                message(FATAL_ERROR "PROJ_SANITIZERS: MSVC supports only 'address', got '${PROJ_SANITIZERS}'.")
            endif()
            target_compile_options(proj_options INTERFACE /fsanitize=address)
            target_link_options(proj_options INTERFACE /INCREMENTAL:NO)
            # ASan and the runtime checks (/RTC1, in the default Debug flags) exclude each other.
            string(REPLACE "/RTC1" "" CMAKE_CXX_FLAGS_DEBUG "${CMAKE_CXX_FLAGS_DEBUG}")
            string(REPLACE "/RTC1" "" CMAKE_C_FLAGS_DEBUG "${CMAKE_C_FLAGS_DEBUG}")
        else()
            list(JOIN PROJ_SANITIZERS "," _proj_sanitizers)
            target_compile_options(proj_options INTERFACE
                -fsanitize=${_proj_sanitizers} -fno-sanitize-recover=all -fno-omit-frame-pointer)
            target_link_options(proj_options INTERFACE -fsanitize=${_proj_sanitizers})
        endif()
        message(STATUS "Sanitizers: ${PROJ_SANITIZERS}")
    endif()

    # --- proj::warnings ----------------------------------------------------------------------
    add_library(proj_warnings INTERFACE)
    add_library(proj::warnings ALIAS proj_warnings)

    if(MSVC)
        target_compile_options(proj_warnings INTERFACE
            /W4
            /wd4100                                  # unreferenced parameter
            # C4263: member function does not override any base class virtual member function
            # C4265: class has virtual functions, but destructor is not virtual
            # C4266: no override available for virtual member function from base; hidden
            $<$<CXX_COMPILER_ID:MSVC>:/w34263 /w34265 /w34266>
            $<$<BOOL:${PROJ_WARNINGS_AS_ERRORS}>:/WX>)
    else()
        target_compile_options(proj_warnings INTERFACE
            -Wall -Wextra
            -Wnon-virtual-dtor
            -Wno-unused-parameter
            $<$<BOOL:${PROJ_WARNINGS_AS_ERRORS}>:-Werror>)
    endif()
endmacro()
