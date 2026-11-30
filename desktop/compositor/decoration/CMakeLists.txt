# JadroOS KWin window decoration (KDecoration3 plugin). Standalone project:
#   cmake -S desktop/compositor/decoration -B build/decoration -G Ninja
#   cmake --build build/decoration && ctest --test-dir build/decoration --output-on-failure
cmake_minimum_required(VERSION 3.21)
project(JadroDecoration VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
include(GNUInstallDirs)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Test)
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
target_link_libraries(org.jadroos.decoration PRIVATE jadro_decoration_style KDecoration3::KDecoration KF6::CoreAddons)
target_compile_options(org.jadroos.decoration PRIVATE -Wall -Wextra)
# Same layout as an installed plugin, so QT_PLUGIN_PATH=<build>/plugins works for testing.
set_target_properties(org.jadroos.decoration PROPERTIES
    PREFIX ""
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/plugins/org.kde.kdecoration3")
install(TARGETS org.jadroos.decoration DESTINATION "${CMAKE_INSTALL_LIBDIR}/qt6/plugins/org.kde.kdecoration3")

enable_testing()
add_executable(test_style tests/test_style.cpp)
target_link_libraries(test_style PRIVATE jadro_decoration_style Qt6::Test)
add_test(NAME test_style COMMAND test_style)
set_tests_properties(test_style PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 60)
