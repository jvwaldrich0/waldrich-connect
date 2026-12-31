# SPDX-License-Identifier: GPL-3.0-or-later
cmake_minimum_required(VERSION 3.24)
project(waldrich-connect VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(APP_ID lu.waldrich.Connect)

find_package(Qt6 6.9 REQUIRED COMPONENTS DBus Quick Svg Widgets LinguistTools)
find_package(Qt6 OPTIONAL_COMPONENTS Test)
find_package(KF6Config REQUIRED)
find_package(KF6WindowSystem REQUIRED)
find_package(KF6CoreAddons REQUIRED)
include(GNUInstallDirs)
qt_standard_project_setup(REQUIRES 6.9 I18N_TRANSLATED_LANGUAGES pt es)

file(GLOB QML_FILES RELATIVE ${CMAKE_SOURCE_DIR} CONFIGURE_DEPENDS qml/*.qml)
set_source_files_properties(qml/Theme.qml qml/Say.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_executable(waldrich-connect src/main.cpp)
qt_add_qml_module(waldrich-connect URI WaldrichConnect
    SOURCES src/service.h src/desktop.h src/desktop.cpp src/frame.h src/frame.cpp src/remote.h src/remote.cpp src/daemon.h src/daemon.cpp src/messages.h src/messages.cpp src/cover.h src/cover.cpp src/mark.h src/mark.cpp
    QML_FILES ${QML_FILES})
target_include_directories(waldrich-connect PRIVATE src)
target_compile_definitions(waldrich-connect PRIVATE QT_NO_CAST_FROM_ASCII QT_NO_KEYWORDS APP_ID="${APP_ID}" APP_VERSION="${PROJECT_VERSION}")
target_compile_options(waldrich-connect PRIVATE -Wall -Wextra)
target_link_libraries(waldrich-connect PRIVATE Qt6::DBus Qt6::Quick Qt6::Svg Qt6::Widgets KF6::ConfigCore KF6::WindowSystem KF6::CoreAddons)
qt_add_resources(waldrich-connect "icon" PREFIX "/" BASE data FILES data/icon.svg)

qt_add_translations(waldrich-connect TS_FILES i18n/waldrich-connect_pt.ts i18n/waldrich-connect_es.ts RESOURCE_PREFIX /i18n)

if(TARGET Qt6::Test)
    enable_testing()
    qt_add_executable(tst_look EXCLUDE_FROM_ALL tests/tst_look.cpp src/desktop.h src/desktop.cpp)
    target_include_directories(tst_look PRIVATE src)
    target_compile_options(tst_look PRIVATE -Wall -Wextra)
    target_link_libraries(tst_look PRIVATE Qt6::Gui Qt6::Qml Qt6::Test KF6::ConfigCore)
    add_test(NAME look COMMAND dbus-run-session -- $<TARGET_FILE:tst_look>) # on a bus of its own, away from the desktop
endif()

configure_file(data/waldrich-connect.desktop.in ${APP_ID}.desktop @ONLY)
install(TARGETS waldrich-connect)
install(FILES ${CMAKE_BINARY_DIR}/${APP_ID}.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES data/icon.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps RENAME ${APP_ID}.svg)
