# SPDX-FileCopyrightText: Rowanion
# SPDX-License-Identifier: MIT

# Cross toolchain for the Raspberry Pi 2 (32-bit) (needs the arm-linux-gnueabihf cross gcc). See RpiCommon.cmake.

set(CMAKE_SYSTEM_PROCESSOR armv7)

set(RPI_SYSROOT     "${RPI_SYSROOT}"     CACHE PATH "Raspberry Pi 2 (32-bit) sysroot")
set(RPI_QT_ROOT_DIR "${RPI_QT_ROOT_DIR}" CACHE PATH "Qt 6 for the Raspberry Pi 2 (32-bit) inside the sysroot")

set(RPI_TOOLCHAIN_PREFIX "arm-linux-gnueabihf-")
set(RPI_PKG_CONFIG_ARCH  "arm-linux-gnueabihf")
set(RPI_CPU_FLAGS        "-mcpu=cortex-a7 -mfpu=neon-vfpv4 -mfloat-abi=hard")

include("${CMAKE_CURRENT_LIST_DIR}/RpiCommon.cmake")
