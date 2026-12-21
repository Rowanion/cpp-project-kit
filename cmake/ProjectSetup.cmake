# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

# Project-wide setup: policies, build types, output and install folders, IDE folders.
#
#   proj_setup_project()                         call once, right after the settings block
#   proj_add_version_info(TARGET <t> ...)        Version.h, commit hash, Windows file properties
#   proj_install_desktop_entry(TARGET <t> ...)   Linux .desktop file and icon on install

include_guard(GLOBAL)

# A macro, so that the variables below are set in the top-level scope.
macro(proj_setup_project)
    # Policies newer than cmake_minimum_required, if this CMake knows them.
    if(POLICY CMP0177)
        cmake_policy(SET CMP0177 NEW)   # install(): normalize DESTINATION paths
    endif()

    # Folders in Visual Studio's solution explorer (and other IDEs that read them).
    set_property(GLOBAL PROPERTY USE_FOLDERS ON)

    # Build types: Debug, Release, RelWithDebInfo. Single-config generators default to Debug.
    get_property(_proj_multi_config GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
    if(_proj_multi_config)
        set(CMAKE_CONFIGURATION_TYPES "Debug;Release;RelWithDebInfo" CACHE STRING
            "Available build configurations" FORCE)
    elseif(NOT CMAKE_BUILD_TYPE)
        set(CMAKE_BUILD_TYPE Debug CACHE STRING "Build type" FORCE)
        set_property(CACHE CMAKE_BUILD_TYPE PROPERTY STRINGS Debug Release RelWithDebInfo)
    endif()

    # Binaries in <build>/bin (multi-config: <build>/bin/<Config>), libraries in <build>/lib.
    # DLLs count as runtime output, so they land next to the executables on Windows.
    set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
    set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib")
    set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib")

    # Without a preset's installDir: install into <build>/install instead of a system folder.
    if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
        set(CMAKE_INSTALL_PREFIX "${CMAKE_BINARY_DIR}/install" CACHE PATH
            "Install path prefix" FORCE)
    endif()
    include(GNUInstallDirs)
endmacro()

# Gives a target the project's identity:
#   - generated Version.h (namespace app_info: name, version, vendor, ... from the settings
#     block) on the include path
#   - generated BuildInfo.cpp with the commit hash and dirty flag, refreshed on every build
#   - Windows: generated .rc with file properties (VERSIONINFO) and, if given, the icon
#
#   proj_add_version_info(TARGET <t> [WIN_ICON <path to .ico, relative to the calling folder>])
function(proj_add_version_info)
    cmake_parse_arguments(PARSE_ARGV 0 _arg "" "TARGET;WIN_ICON" "")
    if(NOT TARGET "${_arg_TARGET}")
        message(FATAL_ERROR "proj_add_version_info: '${_arg_TARGET}' is not a target.")
    endif()

    set(_templates "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/templates")
    set(_generated "${PROJECT_BINARY_DIR}/generated")

    # Shared by all targets: Version.h at configure time, BuildInfo.cpp on every build.
    if(NOT TARGET proj_build_info)
        configure_file("${_templates}/Version.h.in" "${_generated}/Version.h" @ONLY)

        find_package(Git QUIET)
        add_custom_target(proj_build_info
            COMMAND "${CMAKE_COMMAND}"
                -DINPUT=${_templates}/BuildInfo.cpp.in
                -DOUTPUT=${_generated}/BuildInfo.cpp
                -DSOURCE_DIR=${PROJECT_SOURCE_DIR}
                -DGIT_EXECUTABLE=${GIT_EXECUTABLE}
                -P "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/scripts/GenerateBuildInfo.cmake"
            BYPRODUCTS "${_generated}/BuildInfo.cpp"
            COMMENT "Updating build info (commit hash)"
            VERBATIM)
        set_target_properties(proj_build_info PROPERTIES FOLDER "Generated")
    endif()

    target_sources(${_arg_TARGET} PRIVATE "${_generated}/Version.h" "${_generated}/BuildInfo.cpp")
    target_include_directories(${_arg_TARGET} PRIVATE "${_generated}")
    add_dependencies(${_arg_TARGET} proj_build_info)
    source_group("Generated" FILES "${_generated}/Version.h" "${_generated}/BuildInfo.cpp")

    if(WIN32)
        set(PROJ_RC_TARGET "${_arg_TARGET}")
        set(PROJ_RC_ICON_LINE "")
        if(_arg_WIN_ICON)
            cmake_path(ABSOLUTE_PATH _arg_WIN_ICON BASE_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
                OUTPUT_VARIABLE _icon)
            set(PROJ_RC_ICON_LINE "IDI_ICON1 ICON \"${_icon}\"")
        endif()
        set(_rc "${CMAKE_CURRENT_BINARY_DIR}/generated/${_arg_TARGET}.rc")
        configure_file("${_templates}/WinResource.rc.in" "${_rc}" @ONLY)
        target_sources(${_arg_TARGET} PRIVATE "${_rc}")
        source_group("Generated" FILES "${_rc}")
    endif()
endfunction()

# Linux desktop integration on install: <target>.desktop in share/applications and the icon in
# share/icons/hicolor/256x256/apps, so the app shows up in application menus with its icon.
# The app should call QGuiApplication::setDesktopFileName("<target>") so that Wayland desktops
# match its windows to this entry. Does nothing on other platforms.
#
#   proj_install_desktop_entry(TARGET <t> ICON <256x256 .png> [CATEGORIES "Utility;"])
function(proj_install_desktop_entry)
    cmake_parse_arguments(PARSE_ARGV 0 _arg "" "TARGET;ICON;CATEGORIES" "")
    if(NOT UNIX OR APPLE)
        return()
    endif()
    if(NOT TARGET "${_arg_TARGET}")
        message(FATAL_ERROR "proj_install_desktop_entry: '${_arg_TARGET}' is not a target.")
    endif()

    set(PROJ_DESKTOP_TARGET "${_arg_TARGET}")
    set(PROJ_DESKTOP_CATEGORIES "${_arg_CATEGORIES}")
    if(NOT PROJ_DESKTOP_CATEGORIES)
        set(PROJ_DESKTOP_CATEGORIES "Utility;")
    endif()
    set(_desktop "${CMAKE_CURRENT_BINARY_DIR}/generated/${_arg_TARGET}.desktop")
    configure_file("${CMAKE_CURRENT_FUNCTION_LIST_DIR}/templates/App.desktop.in" "${_desktop}" @ONLY)

    install(FILES "${_desktop}" DESTINATION "${CMAKE_INSTALL_DATADIR}/applications")
    install(FILES "${_arg_ICON}"
        DESTINATION "${CMAKE_INSTALL_DATADIR}/icons/hicolor/256x256/apps"
        RENAME "${_arg_TARGET}.png")
endfunction()
