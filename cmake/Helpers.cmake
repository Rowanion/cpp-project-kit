# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

# General helpers for target CMakeLists.txt files.
#
#   proj_add_sources(TARGET <t> DIRECTORIES <dir>...)   add all source files below the folders
#   proj_get_win32_winnt(<out_var>)                     _WIN32_WINNT value for the target Windows

include_guard(GLOBAL)

# Adds every C/C++ source, header, Qt .ui and .qrc file below the given folders (relative to the
# calling CMakeLists.txt) to TARGET, plus Windows .rc files when building for Windows. The
# folder layout is mirrored in IDEs that show source groups (Visual Studio, Qt Creator).
# New files are picked up on the next build (CONFIGURE_DEPENDS), no manual re-configure needed.
function(proj_add_sources)
    cmake_parse_arguments(PARSE_ARGV 0 _arg "" "TARGET" "DIRECTORIES")
    if(NOT TARGET "${_arg_TARGET}")
        message(FATAL_ERROR "proj_add_sources: '${_arg_TARGET}' is not a target.")
    endif()

    set(_extensions c cpp h hpp ui qrc)
    if(WIN32)
        list(APPEND _extensions rc)
    endif()

    foreach(_dir IN LISTS _arg_DIRECTORIES)
        cmake_path(ABSOLUTE_PATH _dir BASE_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}" OUTPUT_VARIABLE _abs)
        if(NOT IS_DIRECTORY "${_abs}")
            message(FATAL_ERROR "proj_add_sources: folder '${_abs}' does not exist.")
        endif()

        set(_globs ${_extensions})
        list(TRANSFORM _globs PREPEND "${_abs}/*.")
        file(GLOB_RECURSE _files CONFIGURE_DEPENDS ${_globs})

        target_sources(${_arg_TARGET} PRIVATE ${_files})
        cmake_path(GET _abs FILENAME _group)
        source_group(TREE "${_abs}" PREFIX "${_group}" FILES ${_files})
        list(APPEND _all ${_files})
    endforeach()

    # A new header re-runs CMake (CONFIGURE_DEPENDS), but not moc: moc only re-runs when its
    # last inputs or the directory's listfiles change, so a new Q_OBJECT class fails to link
    # ("undefined reference to vtable"). Writing the file list into an included file makes it a
    # listfile; file(CONFIGURE) rewrites it only when the list changes, so moc re-runs exactly
    # when files are added or removed. One file per call, so two calls for one target don't
    # overwrite each other.
    string(SHA1 _id "${_arg_DIRECTORIES}")
    string(SUBSTRING "${_id}" 0 8 _id)
    list(TRANSFORM _all PREPEND "# ")
    string(JOIN "\n" _content ${_all})
    set(_list "${CMAKE_CURRENT_BINARY_DIR}/CMakeFiles/proj_sources/${_arg_TARGET}_${_id}.cmake")
    file(CONFIGURE OUTPUT "${_list}" CONTENT "${_content}\n" @ONLY)
    include("${_list}")
endfunction()

# Value for _WIN32_WINNT matching the targeted Windows version (CMAKE_SYSTEM_VERSION),
# e.g. "0x0A00" for Windows 10 and 11. Empty when not building for Windows.
function(proj_get_win32_winnt out_var)
    set(_value "")
    if(WIN32 AND CMAKE_SYSTEM_VERSION MATCHES "^([0-9]+)\\.([0-9]+)")
        math(EXPR _value "(${CMAKE_MATCH_1} << 8) | ${CMAKE_MATCH_2}" OUTPUT_FORMAT HEXADECIMAL)
        string(REGEX REPLACE "^0x" "" _hex "${_value}")
        string(TOUPPER "${_hex}" _hex)
        string(LENGTH "${_hex}" _len)
        while(_len LESS 4)
            string(PREPEND _hex "0")
            math(EXPR _len "${_len} + 1")
        endwhile()
        set(_value "0x${_hex}")
    endif()
    set(${out_var} "${_value}" PARENT_SCOPE)
endfunction()
