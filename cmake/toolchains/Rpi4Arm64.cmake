# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

# Cross toolchain for the Raspberry Pi 4 (64-bit) (needs the aarch64-linux-gnu cross gcc). See RpiCommon.cmake.

set(CMAKE_SYSTEM_PROCESSOR aarch64)

set(RPI_SYSROOT     "${RPI_SYSROOT}"     CACHE PATH "Raspberry Pi 4 (64-bit) sysroot")
set(RPI_QT_ROOT_DIR "${RPI_QT_ROOT_DIR}" CACHE PATH "Qt 6 for the Raspberry Pi 4 (64-bit) inside the sysroot")

set(RPI_TOOLCHAIN_PREFIX "aarch64-linux-gnu-")
set(RPI_PKG_CONFIG_ARCH  "aarch64-linux-gnu")
set(RPI_CPU_FLAGS        "-mcpu=cortex-a72")

include("${CMAKE_CURRENT_LIST_DIR}/RpiCommon.cmake")
