cmake_minimum_required(VERSION 3.20)

project(
	asteroid-cosmic-surf
	VERSION 0.1.0
	DESCRIPTION "Cosmic Surf: web browser for AsteroidOS (WPE WebKit)"
)

find_package(ECM REQUIRED NO_MODULE)
find_package(AsteroidApp6 REQUIRED)

set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH} ${ASTEROID_MODULE_PATH})

include(FeatureSummary)
include(GNUInstallDirs)
include(ECMFindQmlModule)
include(Asteroid6CMakeSettings)
include(Asteroid6Translations)

add_subdirectory(src)

configure_file(
	${CMAKE_CURRENT_SOURCE_DIR}/runscript.in
	${CMAKE_BINARY_DIR}/${CMAKE_PROJECT_NAME}
	@ONLY
)

install(
	PROGRAMS ${CMAKE_BINARY_DIR}/${CMAKE_PROJECT_NAME}
	DESTINATION ${CMAKE_INSTALL_BINDIR}
)

generate_desktop(${CMAKE_SOURCE_DIR} ${CMAKE_PROJECT_NAME})

# Reusable developer wrapper: org.asteroid.webview QML module
# (provisional name, pending upstream naming). Pure QML, so it
# installs alongside the app and other apps can import it once
# this package (or a future split-out package) is installed.
install(
	FILES
		qml/org/asteroid/webview/qmldir
		qml/org/asteroid/webview/AsteroidWebView.qml
	DESTINATION ${CMAKE_INSTALL_LIBDIR}/qml/org/asteroid/webview
)

feature_summary(WHAT ALL FATAL_ON_MISSING_REQUIRED_PACKAGES)

set(CMAKE_INSTALL_SO_NO_EXE 0 CACHE INTERNAL "Install .so files with execute permission.")
set(CPACK_GENERATOR "DEB")
string(TOLOWER "${CMAKE_PROJECT_NAME}" lcproject_name)
set(CPACK_DEBIAN_FILE_NAME "${lcproject_name}-${CMAKE_PROJECT_VERSION}.ipk")
set(CPACK_STRIP_FILES TRUE)
if ($ENV{OECORE_TARGET_ARCH} MATCHES "i686")
    set(CPACK_DEBIAN_PACKAGE_ARCHITECTURE "qemux86")
else()
    set(CPACK_DEBIAN_PACKAGE_ARCHITECTURE "armv7vehf-neon")
endif()
if (NOT CPACK_PACKAGE_CONTACT) 
    set(CPACK_PACKAGE_CONTACT bogus@example.org)
    message(WARNING "No package contact specified: using ${CPACK_PACKAGE_CONTACT}")
endif()
# qtwpe is a runtime QML import (org.wpewebkit.qtwpe), not a
# link dependency: the shell builds without the engine, but
# the package must declare it so opkg pulls the plugin (and,
# through it, wpewebkit) on device. Package name from
# meta-webkit's wpewebkit recipe (PACKAGES +=
# ${PN}-qtwpe-qml-plugin).
# asteroid-virtualkeyboard provides the QtQuick VirtualKeyboard
# "watch" style (meta-asteroid recipe
# recipes-asteroid/asteroid-virtualkeyboard) used for address
# entry; declared so the onscreen keyboard is guaranteed
# present, not just whatever the image happens to ship.
set(CPACK_DEBIAN_PACKAGE_DEPENDS "libasteroidapp6-2, wpewebkit-qtwpe-qml-plugin, asteroid-virtualkeyboard")
include(CPack)
