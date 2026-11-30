# JadroOS KWin window decoration (KDecoration3 plugin). Standalone project:
#   cmake -S desktop/compositor/decoration -B build/decoration -G Ninja
#   cmake --build build/decoration && ctest --test-dir build/decoration --output-on-failure
cmake_minimum_required(VERSION 3.21)
project(JadroDecoration VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
include(GNUInstallDirs)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Widgets DBus Test)
find_package(KF6CoreAddons REQUIRED)
find_package(KDecoration3 REQUIRED)

set(JADRO_TOKENS_INCLUDE "${CMAKE_CURRENT_SOURCE_DIR}/../../design-system/cpp")

# Style: colors, layout, painting, shadow. No KDecoration types, so it is unit-tested.
add_library(jadro_decoration_style STATIC src/style.cpp)
target_include_directories(jadro_decoration_style PUBLIC src "${JADRO_TOKENS_INCLUDE}")
target_link_libraries(jadro_decoration_style PUBLIC Qt6::Gui)
set_target_properties(jadro_decoration_style PROPERTIES POSITION_INDEPENDENT_CODE ON)
target_compile_options(jadro_decoration_style PRIVATE -Wall -Wextra)

# The plugin KWin loads. Its file name is the decoration id used in kwinrc.
add_library(org.jadroos.decoration MODULE src/plugin.cpp src/decoration.cpp src/button.cpp)
# Widgets: the snap layout menu (KDecoration's popup takes a QMenu). DBus: running the layout's
# KWin shortcut action.
target_link_libraries(org.jadroos.decoration PRIVATE jadro_decoration_style KDecoration3::KDecoration KF6::CoreAddons
    Qt6::Widgets Qt6::DBus)
target_compile_options(org.jadroos.decoration PRIVATE -Wall -Wextra)
# Same layout as an installed plugin, so QT_PLUGIN_PATH=<build>/plugins works for testing.
set_target_properties(org.jadroos.decoration PROPERTIES
    PREFIX ""
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/plugins/org.kde.kdecoration3")
install(TARGETS org.jadroos.decoration DESTINATION "${CMAKE_INSTALL_LIBDIR}/qt6/plugins/org.kde.kdecoration3")

enable_testing()
add_executable(test_style tests/test_style.cpp)
target_link_libraries(test_style PRIVATE jadro_decoration_style Qt6::Test)
target_compile_definitions(test_style PRIVATE
    JADRO_SNAP_SCRIPT="${CMAKE_CURRENT_SOURCE_DIR}/../scripts/snap/contents/code/main.js")
add_test(NAME test_style COMMAND test_style)
set_tests_properties(test_style PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 60)

# Dev-only pointer driver for testing hover/clicks in the nested session. Built when the
# Wayland client library and wayland-scanner are available; never installed.
find_package(PkgConfig QUIET)
if(PkgConfig_FOUND)
    pkg_check_modules(WAYLAND_CLIENT QUIET IMPORTED_TARGET wayland-client)
endif()
find_program(WAYLAND_SCANNER wayland-scanner)
if(WAYLAND_CLIENT_FOUND AND WAYLAND_SCANNER)
    enable_language(C)
    set(_fi_xml "${CMAKE_CURRENT_SOURCE_DIR}/dev/fake-input/fake-input-client.xml")
    set(_fi_gen "${CMAKE_CURRENT_BINARY_DIR}/fake-input")
    file(MAKE_DIRECTORY "${_fi_gen}")
    add_custom_command(
        OUTPUT "${_fi_gen}/fake-input-client-protocol.h" "${_fi_gen}/fake-input-protocol.c"
        COMMAND "${WAYLAND_SCANNER}" client-header "${_fi_xml}" "${_fi_gen}/fake-input-client-protocol.h"
        COMMAND "${WAYLAND_SCANNER}" private-code "${_fi_xml}" "${_fi_gen}/fake-input-protocol.c"
        DEPENDS "${_fi_xml}")
    add_executable(jadro-fake-input dev/fake-input/jadro-fake-input.c "${_fi_gen}/fake-input-protocol.c")
    target_include_directories(jadro-fake-input PRIVATE "${_fi_gen}")
    target_link_libraries(jadro-fake-input PRIVATE PkgConfig::WAYLAND_CLIENT)
    target_compile_options(jadro-fake-input PRIVATE -Wall -Wextra)
endif()
