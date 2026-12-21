# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

# Helpers for developing and debugging the CMake setup itself. Nothing in the build depends on
# them; call them temporarily while investigating.
#
#   proj_dump_vars([MATCHING <regex>] [FATAL])      print variables (and stop configuring)
#   proj_get_vars(<out> [PREFIX <p>] [SUFFIX <s>])  names of variables matching prefix/suffix
#   proj_print_list(<list_var>)                     print a list with indices
#   proj_require_var(<var> [MESSAGE <text>])        stop if a variable is undefined or empty
#   proj_list_replace_at(<list_var> <index> <value>) replace one list entry in the caller's list
#   proj_dump_target(<target>)                      print a target's key properties

include_guard(GLOBAL)

function(proj_dump_vars)
    cmake_parse_arguments(PARSE_ARGV 0 _arg "FATAL" "MATCHING" "")
    get_cmake_property(_names VARIABLES)
    list(SORT _names)
    foreach(_name IN LISTS _names)
        if(NOT _arg_MATCHING OR _name MATCHES "${_arg_MATCHING}")
            message(STATUS "${_name}=${${_name}}")
        endif()
    endforeach()
    if(_arg_FATAL)
        message(FATAL_ERROR "proj_dump_vars: stopped on request (FATAL).")
    endif()
endfunction()

function(proj_get_vars out_var)
    cmake_parse_arguments(PARSE_ARGV 1 _arg "" "PREFIX;SUFFIX" "")
    get_cmake_property(_names VARIABLES)
    set(_result "")
    foreach(_name IN LISTS _names)
        if(_name MATCHES "^${_arg_PREFIX}[A-Za-z0-9_]*${_arg_SUFFIX}$")
            get_property(_type CACHE "${_name}" PROPERTY TYPE)
            if(NOT _type STREQUAL "STATIC")
                list(APPEND _result "${_name}")
            endif()
        endif()
    endforeach()
    set(${out_var} "${_result}" PARENT_SCOPE)
endfunction()

function(proj_print_list list_var)
    list(LENGTH ${list_var} _length)
    message(STATUS "${list_var} [${_length}]:")
    set(_index 0)
    foreach(_entry IN LISTS ${list_var})
        message(STATUS "  ${_index}: ${_entry}")
        math(EXPR _index "${_index} + 1")
    endforeach()
endfunction()

function(proj_require_var var)
    cmake_parse_arguments(PARSE_ARGV 1 _arg "" "MESSAGE" "")
    if(NOT DEFINED ${var} OR "${${var}}" STREQUAL "")
        if(_arg_MESSAGE)
            message(FATAL_ERROR "${_arg_MESSAGE}")
        endif()
        message(FATAL_ERROR "Variable '${var}' must be set and not empty.")
    endif()
endfunction()

function(proj_list_replace_at list_var index value)
    list(REMOVE_AT ${list_var} ${index})
    list(INSERT ${list_var} ${index} "${value}")
    set(${list_var} "${${list_var}}" PARENT_SCOPE)
endfunction()

# Prints the raw property values; generator expressions are shown unevaluated.
function(proj_dump_target target)
    include(CMakePrintHelpers)
    cmake_print_properties(TARGETS ${target} PROPERTIES
        TYPE SOURCES
        INCLUDE_DIRECTORIES COMPILE_DEFINITIONS COMPILE_OPTIONS COMPILE_FEATURES
        LINK_LIBRARIES LINK_OPTIONS
        INTERFACE_INCLUDE_DIRECTORIES INTERFACE_COMPILE_DEFINITIONS INTERFACE_LINK_LIBRARIES)
endfunction()
