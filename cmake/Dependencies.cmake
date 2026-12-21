# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

# Third-party dependencies and license files.
#
#   proj_setup_dependencies()                         the one place where this project's
#                                                     dependencies are declared (edit below)
#   proj_collect_shared_deps(TARGET <t> OUT <var>)    shared-library targets <t> links, directly
#                                                     or indirectly (for deploying DLLs / .so)
#   proj_install_licenses([QT])                       install license texts and notices
#
# Every dependency ends up as a namespaced target (e.g. fmt::fmt) that targets link with
# target_link_libraries(); nothing is passed around in variables.

include_guard(GLOBAL)

# Called from the top-level CMakeLists.txt before the targets, so every target can link the
# results. The three ways to add a dependency, each with a commented example:
function(proj_setup_dependencies)
    # 1) Committed (vendored): the sources live in 3rdParty/<name>/ with their own
    #    CMakeLists.txt and LICENSE file. SYSTEM keeps their warnings out of our build.
    #
    #    add_subdirectory("${PROJECT_SOURCE_DIR}/3rdParty/miniaudio"
    #                     "${PROJECT_BINARY_DIR}/3rdParty/miniaudio" SYSTEM)

    # 2) FetchContent: downloaded at configure time, pinned to an exact tag or commit.
    #    FIND_PACKAGE_ARGS uses an installed package first and only downloads as a fallback.
    #    Offline / shared download folder: set FETCHCONTENT_FULLY_DISCONNECTED and
    #    FETCHCONTENT_BASE_DIR in your CMakeUserPresets.json.
    #
    #    include(FetchContent)
    #    FetchContent_Declare(fmt
    #        GIT_REPOSITORY https://github.com/fmtlib/fmt.git
    #        GIT_TAG        11.1.4             # or a full commit hash
    #        GIT_SHALLOW    TRUE
    #        SYSTEM
    #        FIND_PACKAGE_ARGS 11)
    #    set(FMT_INSTALL OFF)                  # the dependency's own options, before MakeAvailable
    #    FetchContent_MakeAvailable(fmt)

    # 3) ExternalProject: for libraries that are not CMake-based or must be built separately
    #    (own toolchain/flags). It builds at build time, so its results do not exist while
    #    configuring: describe them with an IMPORTED target. BUILD_BYPRODUCTS is required for
    #    Ninja to know where the library comes from.
    #
    #    include(ExternalProject)
    #    set(_prefix "${PROJECT_BINARY_DIR}/3rdParty/foo")
    #    set(_lib "${_prefix}/lib/${CMAKE_STATIC_LIBRARY_PREFIX}foo${CMAKE_STATIC_LIBRARY_SUFFIX}")
    #    ExternalProject_Add(foo_external
    #        URL             https://example.com/foo-1.2.3.tar.gz
    #        URL_HASH        SHA256=<hash>
    #        CONFIGURE_COMMAND <SOURCE_DIR>/configure --prefix=<INSTALL_DIR> --disable-shared
    #        INSTALL_DIR     "${_prefix}"
    #        BUILD_BYPRODUCTS "${_lib}")
    #    file(MAKE_DIRECTORY "${_prefix}/include")   # must exist when the target is defined
    #    add_library(foo::foo STATIC IMPORTED GLOBAL)
    #    set_target_properties(foo::foo PROPERTIES
    #        IMPORTED_LOCATION "${_lib}"
    #        INTERFACE_INCLUDE_DIRECTORIES "${_prefix}/include")
    #    add_dependencies(foo::foo foo_external)

    # This project's dependencies go here.
endfunction()

# Collects all SHARED_LIBRARY targets that TARGET links against, directly or through other
# targets. Use it to copy or install their DLLs / .so files, e.g.:
#   proj_collect_shared_deps(TARGET app OUT _libs)
#   foreach(_lib IN LISTS _libs)
#       install(FILES $<TARGET_FILE:${_lib}> DESTINATION ${CMAKE_INSTALL_BINDIR})
#   endforeach()
function(proj_collect_shared_deps)
    cmake_parse_arguments(PARSE_ARGV 0 _arg "" "TARGET;OUT" "")
    if(NOT TARGET "${_arg_TARGET}")
        message(FATAL_ERROR "proj_collect_shared_deps: '${_arg_TARGET}' is not a target.")
    endif()

    set(_visited "")
    set(_queue "")
    get_target_property(_direct ${_arg_TARGET} LINK_LIBRARIES)
    if(_direct)
        list(APPEND _queue ${_direct})
    endif()

    while(_queue)
        list(POP_FRONT _queue _dep)
        if(NOT TARGET "${_dep}" OR "${_dep}" IN_LIST _visited)
            continue()
        endif()
        list(APPEND _visited "${_dep}")
        get_target_property(_next ${_dep} INTERFACE_LINK_LIBRARIES)
        if(_next)
            list(APPEND _queue ${_next})
        endif()
    endwhile()

    set(_shared "")
    foreach(_dep IN LISTS _visited)
        get_target_property(_type ${_dep} TYPE)
        if(_type STREQUAL "SHARED_LIBRARY")
            list(APPEND _shared "${_dep}")
        endif()
    endforeach()
    set(${_arg_OUT} "${_shared}" PARENT_SCOPE)
endfunction()

# Installs license texts into <prefix>/share/doc/<project>/:
#   - LICENSE and LICENSES/ of this project
#   - 3rdParty/<name>/LICENSE* of every vendored dependency
#   - with QT: a notice that names the Qt version used, its license and where its source is
#     (Qt's LGPLv3 obligations when shipping Qt), plus the LGPL/GPL texts from kit/LICENSES/
function(proj_install_licenses)
    cmake_parse_arguments(PARSE_ARGV 0 _arg "QT" "" "")
    set(_dest "${CMAKE_INSTALL_DOCDIR}")

    install(FILES "${PROJECT_SOURCE_DIR}/LICENSE" DESTINATION "${_dest}")
    install(DIRECTORY "${PROJECT_SOURCE_DIR}/LICENSES/" DESTINATION "${_dest}/LICENSES")

    file(GLOB _vendored LIST_DIRECTORIES true "${PROJECT_SOURCE_DIR}/3rdParty/*")
    foreach(_dir IN LISTS _vendored)
        if(IS_DIRECTORY "${_dir}")
            cmake_path(GET _dir FILENAME _name)
            file(GLOB _licenses "${_dir}/LICENSE*" "${_dir}/COPYING*")
            if(_licenses)
                install(FILES ${_licenses} DESTINATION "${_dest}/3rdParty/${_name}")
            endif()
        endif()
    endforeach()

    if(_arg_QT)
        if(NOT Qt6_VERSION)
            message(FATAL_ERROR "proj_install_licenses(QT): Qt is not loaded (call proj_setup_qt() first).")
        endif()
        set(PROJ_QT_VERSION "${Qt6_VERSION}")
        set(PROJ_QT_VERSION_MAJOR_MINOR "${Qt6_VERSION_MAJOR}.${Qt6_VERSION_MINOR}")
        set(_notice "${PROJECT_BINARY_DIR}/generated/ThirdPartyNotices.txt")
        set(_kit "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/..")
        configure_file("${_kit}/cmake/templates/ThirdPartyNotices.txt.in" "${_notice}" @ONLY)
        install(FILES "${_notice}" DESTINATION "${_dest}")
        install(FILES "${_kit}/LICENSES/LGPL-3.0-only.txt" "${_kit}/LICENSES/GPL-3.0-only.txt"
            DESTINATION "${_dest}/LICENSES")
    endif()
endfunction()
