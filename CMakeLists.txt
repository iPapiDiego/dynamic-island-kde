cmake_minimum_required(VERSION 3.24)
project(dynamic-island LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Without this an unset type builds with no optimisation at all.
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

find_package(Qt6 6.8 REQUIRED COMPONENTS Gui Quick QuickTest DBus Network Widgets ShaderTools Concurrent LinguistTools)
find_package(KF6CalendarCore REQUIRED)
find_package(KF6GuiAddons REQUIRED)
find_package(KF6Config REQUIRED)
find_package(KF6IdleTime REQUIRED)
find_package(KF6GlobalAccel REQUIRED)
find_package(KF6WindowSystem REQUIRED)
find_package(PkgConfig REQUIRED)
pkg_check_modules(DBUS1 REQUIRED IMPORTED_TARGET dbus-1)
find_package(LayerShellQt REQUIRED)
qt_standard_project_setup(REQUIRES 6.8 I18N_SOURCE_LANGUAGE en I18N_TRANSLATED_LANGUAGES es)

qt_add_executable(dynamic-island src/main.cpp src/surfacekeeper.h src/surfacekeeper.cpp)
qt_add_qml_module(dynamic-island
    URI Island
    SOURCES src/inputregion.h src/inputregion.cpp src/notifier.h src/notifier.cpp src/systemstatus.h src/systemstatus.cpp src/systemstats.h src/systemstats.cpp src/appconfig.h src/appconfig.cpp src/calendarsource.h src/calendarsource.cpp src/clipboardhistory.h src/clipboardhistory.cpp src/notesstore.h src/notesstore.cpp src/todostore.h src/todostore.cpp src/covercolor.h src/covercolor.cpp src/blursettings.h src/blursettings.cpp src/windowactivator.h src/windowactivator.cpp src/notificationwatcher.h src/notificationwatcher.cpp src/notificationlog.h src/notificationlog.cpp src/bluetoothwatcher.h src/bluetoothwatcher.cpp src/plasmasettings.h src/plasmasettings.cpp src/camerawatcher.h src/camerawatcher.cpp src/capslockwatcher.h src/capslockwatcher.cpp src/updateswatcher.h src/updateswatcher.cpp src/jobwatcher.h src/jobwatcher.cpp src/fullscreenwatcher.h src/fullscreenwatcher.cpp src/panelshortcut.h src/panelshortcut.cpp src/mpriseeks.h src/mpriseeks.cpp
    QML_FILES qml/PillClock.qml qml/Main.qml qml/logic.js qml/PlayerSource.qml qml/MprisPlayers.qml qml/Bars.qml qml/Island.qml qml/ControlButton.qml qml/CoverArt.qml qml/MusicPlayer.qml qml/HomePanel.qml qml/TimerModel.qml qml/TimerCard.qml qml/QuickButtons.qml qml/weather.js qml/WeatherSource.qml qml/WeatherCard.qml qml/MonthCalendar.qml qml/UpNext.qml qml/MusicCard.qml qml/Prefs.qml qml/Tape.qml qml/TimerTab.qml qml/Pill.qml qml/PixelCat.qml qml/IdleArt.qml qml/VolumeSlider.qml qml/Mixer.qml qml/SoundSource.qml qml/SettingsWindow.qml qml/ClipboardTab.qml qml/NotesTab.qml qml/AlertView.qml qml/ShelfTab.qml qml/QuickLinksTab.qml qml/ColorTab.qml qml/JobsModel.qml qml/NotificationHistory.qml qml/NotificationsTab.qml qml/TodoList.qml qml/LyricsSource.qml qml/LyricsView.qml qml/UpdatesTab.qml qml/Slide.qml qml/TourCard.qml qml/PillMenu.qml qml/PeekSeekBar.qml qml/LivePosition.qml qml/CoverFlyer.qml qml/BluetoothDevices.qml qml/SystemTab.qml qml/LazyWindow.qml qml/Spring.qml
)
target_include_directories(dynamic-island PRIVATE src)
qt_add_resources(dynamic-island "kwin" PREFIX "/" FILES data/kwin/fullscreen.js)
qt_add_shaders(dynamic-island "shaders" PREFIX "/" FILES shaders/aurora.frag shaders/wave.frag shaders/fireflies.frag)
target_link_libraries(dynamic-island PRIVATE Qt6::Widgets Qt6::Quick Qt6::DBus Qt6::Network Qt6::Concurrent KF6::CalendarCore KF6::GuiAddons KF6::ConfigCore KF6::IdleTime KF6::GlobalAccel KF6::WindowSystem PkgConfig::DBUS1 LayerShellQt::Interface)

# Compiled into the binary under :/i18n; `cmake --build build --target update_translations` refreshes the .ts.
qt_add_translations(dynamic-island TS_FILES i18n/dynamic-island_es.ts)

include(GNUInstallDirs)
install(TARGETS dynamic-island)
# The start menu (menu/): a QML-only Plasma widget, nothing to build.
install(DIRECTORY menu/package/ DESTINATION ${CMAKE_INSTALL_DATADIR}/plasma/plasmoids/io.github.ipapidiego.menuisla)
# The island's formulas, so the menu's colours are worked out the same way.
install(FILES qml/logic.js DESTINATION ${CMAKE_INSTALL_DATADIR}/plasma/plasmoids/io.github.ipapidiego.menuisla/contents/code)
# The island's spring, for the menu's opening.
install(FILES qml/Spring.qml DESTINATION ${CMAKE_INSTALL_DATADIR}/plasma/plasmoids/io.github.ipapidiego.menuisla/contents/ui)

enable_testing()
find_program(QMLTESTRUNNER qmltestrunner HINTS ${QT6_INSTALL_PREFIX}/${QT6_INSTALL_BINS} /usr/lib64/qt6/bin /usr/lib/qt6/bin REQUIRED)
add_test(NAME qml COMMAND ${QMLTESTRUNNER} -input ${CMAKE_SOURCE_DIR}/tests -import ${CMAKE_BINARY_DIR})
# Hidden window: the tests simulate the mouse, and a visible one pops up on screen and catches the real pointer.
# The tests expect English, with English dates and numbers, whatever the machine's language.
set_tests_properties(qml PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;LC_ALL=en_US.UTF-8;LANGUAGE=en")

# Runs the built island on a private bus and a throwaway HOME.
add_test(NAME lifecycle COMMAND ${CMAKE_SOURCE_DIR}/tests/lifecycle.sh $<TARGET_FILE:dynamic-island>)
set_tests_properties(lifecycle PROPERTIES TIMEOUT 90)

# The real island in a virtual KWin, losing its screen and getting it back.
add_test(NAME output_hotplug COMMAND ${CMAKE_SOURCE_DIR}/tests/output_hotplug.sh $<TARGET_FILE:dynamic-island>)
set_tests_properties(output_hotplug PROPERTIES TIMEOUT 120 SKIP_RETURN_CODE 77)

add_test(NAME menu_translations COMMAND ${CMAKE_SOURCE_DIR}/tests/menu_translations.sh)
# The menu's style runs on a staged copy: its logic.js is the island's, put in place by CMake.
foreach(file IN ITEMS menu/package/contents/ui/IslaStyle.qml:ui/IslaStyle.qml qml/logic.js:code/logic.js menu/tests/tst_islastyle.qml:tst_islastyle.qml
        menu/package/contents/ui/IslaShape.qml:ui/IslaShape.qml menu/tests/tst_islashape.qml:tst_islashape.qml
        menu/package/contents/ui/IslaEffectsHost.qml:ui/IslaEffectsHost.qml menu/tests/tst_effectshost.qml:tst_effectshost.qml
        menu/package/contents/ui/IslaGrow.qml:ui/IslaGrow.qml qml/Spring.qml:ui/Spring.qml menu/tests/tst_islagrow.qml:tst_islagrow.qml)
    string(REPLACE ":" ";" file ${file})
    list(GET file 0 from)
    list(GET file 1 to)
    configure_file(${from} ${CMAKE_BINARY_DIR}/menu-test/${to} COPYONLY)
endforeach()
# The menu's only compiled part: blur behind its own outline (menu/effects/). A plasmoid can't ship
# QML from a system path here, so it is a plugin loaded from the plasmoid's own ui/effects/.
add_library(islaeffects MODULE menu/effects/islaeffects.cpp menu/effects/islaeffects.h menu/effects/plugin.cpp)
set_target_properties(islaeffects PROPERTIES AUTOMOC ON LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/menu-test/ui/effects)
target_link_libraries(islaeffects PRIVATE Qt6::Qml Qt6::Gui Qt6::DBus KF6::WindowSystem LayerShellQt::Interface)
configure_file(menu/effects/qmldir ${CMAKE_BINARY_DIR}/menu-test/ui/effects/qmldir COPYONLY)
set(MENU_EFFECTS_DIR ${CMAKE_INSTALL_DATADIR}/plasma/plasmoids/io.github.ipapidiego.menuisla/contents/ui/effects)
# Removed first: writing over a library plasmashell has loaded would crash it.
install(CODE "file(REMOVE \"\$ENV{DESTDIR}\${CMAKE_INSTALL_PREFIX}/${MENU_EFFECTS_DIR}/libislaeffects.so\")")
install(TARGETS islaeffects LIBRARY DESTINATION ${MENU_EFFECTS_DIR})
install(FILES menu/effects/qmldir DESTINATION ${MENU_EFFECTS_DIR})
# Keeps KWin's fade off the menu; the module loads it by this name, which carries its version.
install(DIRECTORY menu/kwin-effect/ DESTINATION ${CMAKE_INSTALL_DATADIR}/kwin/effects/menuisla-nofade-1)

add_test(NAME menu_style COMMAND ${QMLTESTRUNNER} -input ${CMAKE_BINARY_DIR}/menu-test)
set_tests_properties(menu_style PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QML_XHR_ALLOW_FILE_READ=1")

configure_file(data/dynamic-island.desktop.in dynamic-island.desktop @ONLY)
install(FILES ${CMAKE_BINARY_DIR}/dynamic-island.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)

find_package(Qt6 REQUIRED COMPONENTS Test)
# A private session bus, so the fake players never meet the real ones.
qt_add_executable(tst_mpriseeks tests/cpp/tst_mpriseeks.cpp src/mpriseeks.cpp src/mpriseeks.h)
target_include_directories(tst_mpriseeks PRIVATE src)
target_link_libraries(tst_mpriseeks PRIVATE Qt6::Test Qt6::DBus Qt6::Qml)
add_test(NAME cpp_mpriseeks COMMAND dbus-run-session -- $<TARGET_FILE:tst_mpriseeks>)
qt_add_executable(tst_systemstatus tests/cpp/tst_systemstatus.cpp src/systemstatus.cpp src/systemstatus.h)
target_include_directories(tst_systemstatus PRIVATE src)
target_link_libraries(tst_systemstatus PRIVATE Qt6::Test Qt6::Gui Qt6::DBus Qt6::Qml KF6::IdleTime)
add_test(NAME cpp_systemstatus COMMAND tst_systemstatus)
qt_add_executable(tst_systemstats tests/cpp/tst_systemstats.cpp src/systemstats.cpp src/systemstats.h src/systemstatus.cpp src/systemstatus.h)
target_include_directories(tst_systemstats PRIVATE src)
target_link_libraries(tst_systemstats PRIVATE Qt6::Test Qt6::Gui Qt6::DBus Qt6::Qml KF6::IdleTime KF6::ConfigCore)
add_test(NAME cpp_systemstats COMMAND tst_systemstats)

qt_add_executable(tst_calendar tests/cpp/tst_calendar.cpp src/calendarsource.cpp src/calendarsource.h)
target_include_directories(tst_calendar PRIVATE src)
target_link_libraries(tst_calendar PRIVATE Qt6::Test Qt6::Network Qt6::Qml Qt6::Concurrent KF6::CalendarCore)
add_test(NAME cpp_calendar COMMAND tst_calendar)

qt_add_executable(tst_appconfig tests/cpp/tst_appconfig.cpp src/appconfig.cpp src/appconfig.h)
target_include_directories(tst_appconfig PRIVATE src)
target_link_libraries(tst_appconfig PRIVATE Qt6::Test Qt6::Qml)
add_test(NAME cpp_appconfig COMMAND tst_appconfig)

qt_add_executable(tst_clipboard tests/cpp/tst_clipboard.cpp src/clipboardhistory.cpp src/clipboardhistory.h)
target_include_directories(tst_clipboard PRIVATE src)
target_link_libraries(tst_clipboard PRIVATE Qt6::Test Qt6::Gui Qt6::Qml KF6::GuiAddons)
add_test(NAME cpp_clipboard COMMAND tst_clipboard)

qt_add_executable(tst_notes tests/cpp/tst_notes.cpp src/notesstore.cpp src/notesstore.h)
target_include_directories(tst_notes PRIVATE src)
target_link_libraries(tst_notes PRIVATE Qt6::Test Qt6::Qml)
add_test(NAME cpp_notes COMMAND tst_notes)

qt_add_executable(tst_todo tests/cpp/tst_todo.cpp src/todostore.cpp src/todostore.h)
target_include_directories(tst_todo PRIVATE src)
target_link_libraries(tst_todo PRIVATE Qt6::Test Qt6::Qml)
add_test(NAME cpp_todo COMMAND tst_todo)

qt_add_executable(tst_covercolor tests/cpp/tst_covercolor.cpp src/covercolor.cpp src/covercolor.h)
target_include_directories(tst_covercolor PRIVATE src)
target_link_libraries(tst_covercolor PRIVATE Qt6::Test Qt6::Gui Qt6::Network Qt6::Qml)
add_test(NAME cpp_covercolor COMMAND tst_covercolor)

qt_add_executable(tst_blursettings tests/cpp/tst_blursettings.cpp src/blursettings.cpp src/blursettings.h)
target_include_directories(tst_blursettings PRIVATE src)
target_link_libraries(tst_blursettings PRIVATE Qt6::Test Qt6::DBus Qt6::Qml KF6::ConfigCore)
add_test(NAME cpp_blursettings COMMAND tst_blursettings)

qt_add_executable(tst_windowactivator tests/cpp/tst_windowactivator.cpp src/windowactivator.cpp src/windowactivator.h)
target_include_directories(tst_windowactivator PRIVATE src)
target_link_libraries(tst_windowactivator PRIVATE Qt6::Test Qt6::DBus Qt6::Qml)
add_test(NAME cpp_windowactivator COMMAND tst_windowactivator)

qt_add_executable(tst_history tests/cpp/tst_history.cpp src/notificationlog.cpp src/notificationlog.h)
target_include_directories(tst_history PRIVATE src)
target_link_libraries(tst_history PRIVATE Qt6::Test Qt6::Qml)
add_test(NAME cpp_history COMMAND tst_history)

qt_add_executable(tst_watchers tests/cpp/tst_watchers.cpp src/notificationwatcher.cpp src/notificationwatcher.h src/jobwatcher.cpp src/jobwatcher.h src/bluetoothwatcher.cpp src/bluetoothwatcher.h
    src/plasmasettings.cpp src/plasmasettings.h src/camerawatcher.cpp src/camerawatcher.h src/capslockwatcher.cpp src/capslockwatcher.h src/updateswatcher.cpp src/updateswatcher.h src/fullscreenwatcher.cpp src/fullscreenwatcher.h src/inputregion.cpp src/inputregion.h src/windowactivator.cpp src/windowactivator.h)
qt_add_resources(tst_watchers "kwin" PREFIX "/" FILES data/kwin/fullscreen.js)
target_include_directories(tst_watchers PRIVATE src)
target_link_libraries(tst_watchers PRIVATE Qt6::Test Qt6::Gui Qt6::DBus Qt6::Qml KF6::ConfigCore KF6::GuiAddons KF6::WindowSystem PkgConfig::DBUS1 LayerShellQt::Interface)
add_test(NAME cpp_watchers COMMAND tst_watchers)
set_tests_properties(cpp_watchers PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)
add_test(NAME cpp_fullscreen_private_bus COMMAND dbus-run-session -- $<TARGET_FILE:tst_watchers> fullScreenWatcherLeavesTheNameAlone)
set_tests_properties(cpp_fullscreen_private_bus PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;ISLAND_PRIVATE_BUS=1")
add_test(NAME cpp_kwin_scripts_private_bus COMMAND dbus-run-session -- $<TARGET_FILE:tst_watchers> kwinScriptsAreStartedWhateverTheirNumber)
set_tests_properties(cpp_kwin_scripts_private_bus PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;ISLAND_PRIVATE_BUS=1")

qt_add_executable(tst_i18n tests/cpp/tst_i18n.cpp src/systemstats.cpp src/systemstats.h src/systemstatus.cpp src/systemstatus.h)
target_include_directories(tst_i18n PRIVATE src)
target_compile_definitions(tst_i18n PRIVATE SPANISH_QM="${CMAKE_BINARY_DIR}/dynamic-island_es.qm" QML_DIR="${CMAKE_SOURCE_DIR}/qml")
target_link_libraries(tst_i18n PRIVATE Qt6::Test Qt6::Gui Qt6::Qml Qt6::Quick Qt6::DBus KF6::IdleTime KF6::ConfigCore)
add_dependencies(tst_i18n dynamic-island)
add_test(NAME cpp_i18n COMMAND tst_i18n)
set_tests_properties(cpp_i18n PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)

get_target_property(LUPDATE Qt6::lupdate IMPORTED_LOCATION)
add_test(NAME translations_complete COMMAND ${CMAKE_SOURCE_DIR}/tests/translations.sh ${LUPDATE} ${CMAKE_SOURCE_DIR})

qt_add_executable(tst_effects menu/tests/tst_effects.cpp menu/effects/islaeffects.cpp menu/effects/islaeffects.h)
target_include_directories(tst_effects PRIVATE menu/effects)
target_link_libraries(tst_effects PRIVATE Qt6::Test Qt6::Gui Qt6::DBus KF6::WindowSystem LayerShellQt::Interface)
add_test(NAME menu_effects COMMAND tst_effects)
set_tests_properties(menu_effects PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)
add_test(NAME menu_effects_private_bus COMMAND dbus-run-session -- $<TARGET_FILE:tst_effects> noFadeEffectIsLoadedOnlyWhenMissing)
set_tests_properties(menu_effects_private_bus PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;ISLAND_PRIVATE_BUS=1")
