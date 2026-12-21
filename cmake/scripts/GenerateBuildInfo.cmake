# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

# Runs on every build (cmake -P), see proj_add_version_info() in cmake/ProjectSetup.cmake.
# Writes OUTPUT from INPUT with the current commit hash and dirty flag. configure_file() leaves
# OUTPUT untouched when nothing changed, so the build only recompiles it after a new commit.
#
# Inputs: -DINPUT=<template> -DOUTPUT=<file> -DSOURCE_DIR=<repo> [-DGIT_EXECUTABLE=<git>]

set(PROJ_GIT_COMMIT "unknown")
set(PROJ_GIT_DIRTY "false")

if(GIT_EXECUTABLE)
    execute_process(
        COMMAND "${GIT_EXECUTABLE}" rev-parse --short=12 HEAD
        WORKING_DIRECTORY "${SOURCE_DIR}"
        OUTPUT_VARIABLE _commit
        OUTPUT_STRIP_TRAILING_WHITESPACE
        RESULT_VARIABLE _result
        ERROR_QUIET)
    if(_result EQUAL 0 AND _commit)
        set(PROJ_GIT_COMMIT "${_commit}")

        execute_process(
            COMMAND "${GIT_EXECUTABLE}" status --porcelain --untracked-files=no
            WORKING_DIRECTORY "${SOURCE_DIR}"
            OUTPUT_VARIABLE _status
            ERROR_QUIET)
        if(_status)
            set(PROJ_GIT_DIRTY "true")
        endif()
    endif()
endif()

configure_file("${INPUT}" "${OUTPUT}" @ONLY)
