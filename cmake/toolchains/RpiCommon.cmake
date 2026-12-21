# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

# Shared part of the Raspberry Pi cross toolchains (Rpi2Armv7, Rpi3Arm64, Rpi4Arm64, Rpi5Arm64).
# Expects RPI_TOOLCHAIN_PREFIX, RPI_PKG_CONFIG_ARCH and RPI_CPU_FLAGS from the including file.
#
# Inputs (cache variables, usually from the rpi presets via environment variables):
#   RPI_SYSROOT       copy of the Pi's root file system (/usr, /lib, ...), required
#   RPI_QT_ROOT_DIR   Qt 6 for the Pi inside the sysroot, only for Qt targets
#   QT_HOST_PATH      Qt 6 for the build machine, same version as on the Pi, only for Qt targets
#                     (Qt runs moc, uic and rcc from there when cross-compiling)

set(CMAKE_SYSTEM_NAME Linux)

if(NOT RPI_SYSROOT)
    message(FATAL_ERROR
        "RPI_SYSROOT is not set. Point it at a copy of the Pi's root file system, e.g. via the\n"
        "environment variable the rpi preset reads (RPI4_SYSROOT for rpi4-release), or\n"
        "  -DRPI_SYSROOT=/opt/sysroots/rpi4")
endif()

set(CMAKE_SYSROOT "${RPI_SYSROOT}")

set(CMAKE_C_COMPILER   "${RPI_TOOLCHAIN_PREFIX}gcc")
set(CMAKE_CXX_COMPILER "${RPI_TOOLCHAIN_PREFIX}g++")
set(CMAKE_ASM_COMPILER "${RPI_TOOLCHAIN_PREFIX}gcc")

set(CMAKE_C_FLAGS_INIT   "${RPI_CPU_FLAGS}")
set(CMAKE_CXX_FLAGS_INIT "${RPI_CPU_FLAGS}")

# Libraries, headers and packages only from the sysroot; programs (moc, git, ...) from the host.
set(CMAKE_FIND_ROOT_PATH "${CMAKE_SYSROOT}")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

set(ENV{PKG_CONFIG_SYSROOT_DIR} "${CMAKE_SYSROOT}")
set(ENV{PKG_CONFIG_LIBDIR}
    "${CMAKE_SYSROOT}/usr/lib/${RPI_PKG_CONFIG_ARCH}/pkgconfig:${CMAKE_SYSROOT}/usr/share/pkgconfig")

# Picked up by cmake/QtSetup.cmake.
if(RPI_QT_ROOT_DIR)
    set(QT_ROOT_DIR "${RPI_QT_ROOT_DIR}" CACHE PATH "Qt 6 for the Pi inside the sysroot")
endif()
