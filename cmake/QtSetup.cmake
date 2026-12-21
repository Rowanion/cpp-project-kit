# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

# Qt 6 setup. Only used by targets that need Qt; a project or a build without Qt targets never
# looks for Qt at all.
#
#   proj_setup_qt()                                     find Qt >= PROJ_QT_MIN_VERSION; call once, in
#                                                       the highest directory that has Qt targets
#   proj_link_qt(TARGET <t> [PUBLIC] MODULES Core ...)  make <t> a Qt target: link the modules, run
#                                                       moc/uic/rcc, Windows: deploy Qt next to an exe
#   proj_install_qt_runtime(TARGET <t>)                 add the Qt runtime to "cmake --install"
#   proj_print_qt_plugins(<Module>)                     debug: list a module's plugins and their files
#
# Which Qt is used: QT_ROOT_DIR if set (e.g. C:/Qt/6.10.1/msvc2022_64), otherwise CMAKE_PREFIX_PATH,
# QTDIR, qmake/qtpaths on PATH, the default Qt installer folders, and finally the system Qt.

include_guard(GLOBAL)

set(QT_ROOT_DIR "" CACHE PATH
    "Root of the Qt installation to build against, e.g. C:/Qt/6.10.1/msvc2022_64. Empty: search.")

option(PROJ_DEPLOY_QT
    "Copy the Qt runtime (libraries, plugins) into the install tree on 'cmake --install'."
    ${WIN32})

# --- internal helpers ------------------------------------------------------------------------------

function(_proj_qt_is_qt6_prefix prefix result)
    file(GLOB _matches
        "${prefix}/lib/cmake/Qt6Core/Qt6CoreConfig.cmake"
        "${prefix}/lib64/cmake/Qt6Core/Qt6CoreConfig.cmake"
        "${prefix}/lib/*/cmake/Qt6Core/Qt6CoreConfig.cmake")
    if(_matches)
        set(${result} TRUE PARENT_SCOPE)
    else()
        set(${result} FALSE PARENT_SCOPE)
    endif()
endfunction()

# Finds a Qt 6 prefix from the usual places. Empty result: leave it to find_package's defaults,
# which covers system Qt on Linux.
function(_proj_qt_detect_prefix result)
    set(_candidates ${CMAKE_PREFIX_PATH})
    if(DEFINED ENV{QTDIR})
        list(APPEND _candidates "$ENV{QTDIR}")
    endif()

    find_program(_proj_qt_tool NAMES qtpaths6 qtpaths qmake6 qmake)
    mark_as_advanced(_proj_qt_tool)
    if(_proj_qt_tool)
        get_filename_component(_tool_bin "${_proj_qt_tool}" DIRECTORY)
        get_filename_component(_tool_prefix "${_tool_bin}" DIRECTORY)
        list(APPEND _candidates "${_tool_prefix}")
    endif()

    # Qt online installer layout: <root>/<version>/<kit>, newest version first.
    foreach(_root "$ENV{SystemDrive}/Qt" "C:/Qt" "$ENV{HOME}/Qt" "/opt/Qt")
        if(_root AND IS_DIRECTORY "${_root}")
            file(GLOB _kits LIST_DIRECTORIES true "${_root}/*/*")
            list(SORT _kits COMPARE NATURAL ORDER DESCENDING)
            list(APPEND _candidates ${_kits})
        endif()
    endforeach()

    list(REMOVE_DUPLICATES _candidates)
    foreach(_candidate IN LISTS _candidates)
        if(IS_DIRECTORY "${_candidate}")
            _proj_qt_is_qt6_prefix("${_candidate}" _is_qt6)
            if(_is_qt6)
                set(${result} "${_candidate}" PARENT_SCOPE)
                return()
            endif()
        endif()
    endforeach()
    set(${result} "" PARENT_SCOPE)
endfunction()

# --- public API ------------------------------------------------------------------------------------

# A macro, so that the find_package() results (Qt's targets and variables) land in the caller's
# scope and are visible to every directory below it.
macro(proj_setup_qt)
    if(NOT PROJ_QT_MIN_VERSION)
        message(FATAL_ERROR "proj_setup_qt: set PROJ_QT_MIN_VERSION (e.g. 6.8) in the top-level CMakeLists.txt.")
    endif()

    if(NOT QT_ROOT_DIR)
        _proj_qt_detect_prefix(_proj_qt_detected)
        if(_proj_qt_detected)
            set(QT_ROOT_DIR "${_proj_qt_detected}" CACHE PATH "Root of the Qt installation to build against." FORCE)
        endif()
    endif()
    if(QT_ROOT_DIR)
        list(PREPEND CMAKE_PREFIX_PATH "${QT_ROOT_DIR}")
    endif()

    # No qt_standard_project_setup(): it switches moc/uic on for every target in this directory
    # and below, Qt-free ones included. proj_link_qt() does that per target instead.
    find_package(Qt6 ${PROJ_QT_MIN_VERSION} REQUIRED COMPONENTS Core)
    # What qt_standard_project_setup() also did: tidy IDEs (Visual Studio) that show the
    # moc/uic helper targets and generated files.
    set_property(GLOBAL PROPERTY AUTOGEN_TARGETS_FOLDER "QtInternalTargets")
    set_property(GLOBAL PROPERTY AUTOGEN_SOURCE_GROUP "Source Files/Generated")

    if(QT_ROOT_DIR)
        message(STATUS "Qt ${Qt6_VERSION} from ${QT_ROOT_DIR} (minimum ${PROJ_QT_MIN_VERSION})")
    else()
        message(STATUS "Qt ${Qt6_VERSION} from system search paths (minimum ${PROJ_QT_MIN_VERSION})")
    endif()
endmacro()

# PUBLIC: for libraries whose headers expose Qt types, so their users get Qt's include paths too.
function(proj_link_qt)
    cmake_parse_arguments(PARSE_ARGV 0 _arg "PUBLIC" "TARGET" "MODULES")
    if(NOT TARGET "${_arg_TARGET}")
        message(FATAL_ERROR "proj_link_qt: '${_arg_TARGET}' is not a target.")
    endif()
    if(NOT _arg_MODULES)
        message(FATAL_ERROR "proj_link_qt: MODULES is empty.")
    endif()
    if(NOT Qt6_FOUND)
        message(FATAL_ERROR "proj_link_qt(${_arg_TARGET}): Qt is not set up here. Call proj_setup_qt() "
            "in this directory or a parent one, before the Qt targets are created.")
    endif()

    find_package(Qt6 ${PROJ_QT_MIN_VERSION} REQUIRED COMPONENTS ${_arg_MODULES})
    list(TRANSFORM _arg_MODULES PREPEND "Qt6::")
    if(_arg_PUBLIC)
        target_link_libraries(${_arg_TARGET} PUBLIC ${_arg_MODULES})
    else()
        target_link_libraries(${_arg_TARGET} PRIVATE ${_arg_MODULES})
    endif()
    set_target_properties(${_arg_TARGET} PROPERTIES AUTOMOC ON AUTOUIC ON AUTORCC ON)

    # MSVC: embed the Qt type visualizers into the PDB, so the Visual Studio debugger (and
    # VSCode's cppvsdbg) show QString etc. readably without any setup. lldb and gdb load their
    # counterparts via .vscode/launch.json (kit/debugging/).
    if(MSVC)
        target_sources(${_arg_TARGET} PRIVATE "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/../debugging/qt6.natvis")
    endif()

    get_target_property(_type ${_arg_TARGET} TYPE)
    if(_type STREQUAL "EXECUTABLE")
        _proj_qt_deploy_post_build(${_arg_TARGET})
    endif()
endfunction()

# Windows only: windeployqt after each build, so the exe starts from the build tree (F5 in an IDE)
# without Qt's bin directory on PATH.
function(_proj_qt_deploy_post_build target)
    if(NOT WIN32)
        return()
    endif()

    find_program(_proj_windeployqt NAMES windeployqt6 windeployqt HINTS "${QT_ROOT_DIR}/bin")
    mark_as_advanced(_proj_windeployqt)
    if(NOT _proj_windeployqt)
        message(WARNING "windeployqt not found: ${target} builds, but needs Qt's bin directory on PATH to start.")
        return()
    endif()

    add_custom_command(TARGET ${target} POST_BUILD
        COMMAND "${_proj_windeployqt}" --verbose 0 --no-translations --no-system-d3d-compiler
                --no-opengl-sw "$<TARGET_FILE:${target}>"
        COMMENT "Deploying the Qt runtime next to ${target}"
        VERBATIM)
endfunction()

# Adds Qt's own deploy step to "cmake --install" when PROJ_DEPLOY_QT is ON (default on Windows).
# Windows: windeployqt. Linux: Qt and its non-system libraries into lib/, plugins, qt.conf next to
# the exe. Meant for a Qt from the Qt installer (or CI packaging). With a distribution Qt in /usr
# it copies the system's whole library chain, down to the dynamic loader, and the installed app
# crashes; hence OFF by default on Linux.
function(proj_install_qt_runtime)
    cmake_parse_arguments(PARSE_ARGV 0 _arg "" "TARGET" "")
    if(NOT PROJ_DEPLOY_QT)
        return()
    endif()
    if(UNIX AND QT6_INSTALL_PREFIX MATCHES "^/usr(/|$)")
        message(WARNING
            "PROJ_DEPLOY_QT is ON with a system Qt (${QT6_INSTALL_PREFIX}). The install tree will "
            "contain copies of system libraries and is unlikely to run. Use a Qt from the Qt "
            "installer for self-contained installs, or set PROJ_DEPLOY_QT=OFF.")
    endif()

    qt_generate_deploy_app_script(
        TARGET ${_arg_TARGET}
        OUTPUT_SCRIPT _deploy_script
        NO_TRANSLATIONS
        NO_UNSUPPORTED_PLATFORM_ERROR)
    install(SCRIPT "${_deploy_script}")
endfunction()

# Debug helper: lists the plugins Qt knows for a module (e.g. Gui) and where their files are.
# Call after proj_link_qt() or find_package() has loaded that module.
function(proj_print_qt_plugins module)
    if(NOT TARGET Qt6::${module})
        message(WARNING "proj_print_qt_plugins: Qt6::${module} is not loaded.")
        return()
    endif()
    get_target_property(_plugins Qt6::${module} QT_PLUGINS)
    if(NOT _plugins)
        message(STATUS "Qt6::${module}: no plugins")
        return()
    endif()
    foreach(_plugin IN LISTS _plugins)
        if(TARGET Qt6::${_plugin})
            get_target_property(_location Qt6::${_plugin} LOCATION)
            message(STATUS "Qt6::${module} plugin ${_plugin}: ${_location}")
        else()
            message(STATUS "Qt6::${module} plugin ${_plugin}: (not loaded)")
        endif()
    endforeach()
endfunction()
