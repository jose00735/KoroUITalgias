# Builds only VLC's Qt interface plugin, from VLC's own source, against the installed VLC.
# cmake -S this-folder -B build -DVLC_SOURCE=/path/to/vlc
cmake_minimum_required(VERSION 3.22)
project(vlc_qt_interface C CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(CMAKE_AUTORCC ON)
find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets Svg DBus)
find_package(KF6WindowSystem REQUIRED)
find_package(PkgConfig REQUIRED)
find_package(Threads REQUIRED)
pkg_check_modules(VLC REQUIRED IMPORTED_TARGET vlc-plugin)
pkg_check_modules(X11 REQUIRED IMPORTED_TARGET x11 xcb xcursor)
if(NOT VLC_VERSION VERSION_GREATER_EQUAL 3.0.20 OR VLC_VERSION VERSION_GREATER_EQUAL 4)
  message(FATAL_ERROR "This is for VLC 3.0, found ${VLC_VERSION}")
endif()

set(qt ${VLC_SOURCE}/modules/gui/qt)
file(GLOB_RECURSE sources ${qt}/*.cpp ${qt}/*.hpp)
list(FILTER sources EXCLUDE REGEX "win32|/tests?/")
# The QuickTime Player look. The patch adds the few lines that use it.
if(EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/quicktime.cpp AND NOT STOCK)
  list(APPEND sources ${CMAKE_CURRENT_SOURCE_DIR}/quicktime.cpp ${CMAKE_CURRENT_SOURCE_DIR}/quicktime.hpp)
endif()

# VLC's headers replace functions that a system does not have. List the ones this system has.
include(CheckSymbolExists)
include(CheckFunctionExists)
set(CMAKE_REQUIRED_LIBRARIES m)
file(STRINGS ${VLC_SOURCE}/include/vlc_fixups.h fixups REGEX "HAVE_[A-Z0-9_]+")
string(REGEX MATCHALL "HAVE_[A-Z0-9_]+" fixups "${fixups}")
list(REMOVE_DUPLICATES fixups)
set(have "")
foreach(name IN LISTS fixups)
  string(REPLACE "HAVE_" "" function ${name})
  string(TOLOWER ${function} function)
  check_function_exists(${function} ${name})
  if(${name})
    string(APPEND have "#define ${name} 1\n")
  endif()
endforeach()
file(WRITE ${CMAKE_BINARY_DIR}/gen/config.h "${have}
#define HAVE_MAX_ALIGN_T 1
#define HAVE_STRUCT_POLLFD 1
#define HAVE_STRUCT_TIMESPEC 1
#define HAVE_STATIC_ASSERT 1
#define ENABLE_NLS 1
#define _THREAD_SAFE 1
#define restrict __restrict
#define __LIBVLC__ 1
#define PACKAGE \"vlc\"
#define PACKAGE_NAME \"vlc\"
#define PACKAGE_VERSION \"${VLC_VERSION}\"
#define PACKAGE_STRING \"vlc ${VLC_VERSION}\"
#define VERSION \"${VLC_VERSION}\"
#define VERSION_MESSAGE \"${VLC_VERSION}\"
#define COPYRIGHT_YEARS \"1996-2026\"
#define COPYRIGHT_MESSAGE \"Copyright © \" COPYRIGHT_YEARS \" the VideoLAN team\"
#define CONFIGURE_LINE \"cupertino-surf\"
#include <vlc_fixups.h>
")

# The sources include the forms as ui/NAME.h
get_target_property(uic Qt6::uic IMPORTED_LOCATION)
if(NOT uic)
  get_target_property(uic Qt6::uic IMPORTED_LOCATION_RELWITHDEBINFO)
endif()
if(NOT uic)
  set(uic ${QT6_INSTALL_PREFIX}/${QT6_INSTALL_LIBEXECS}/uic)
endif()
file(GLOB forms ${qt}/ui/*.ui)
file(MAKE_DIRECTORY ${CMAKE_BINARY_DIR}/gen/ui)
foreach(form IN LISTS forms)
  get_filename_component(name ${form} NAME_WE)
  add_custom_command(OUTPUT ${CMAKE_BINARY_DIR}/gen/ui/${name}.h DEPENDS ${form}
    COMMAND sh -c "{ echo '#define Q_(a,b) QString::fromUtf8( _(a) )'; '${uic}' -tr Q_ '${form}'; } > '${CMAKE_BINARY_DIR}/gen/ui/${name}.h'" VERBATIM)
  list(APPEND headers ${CMAKE_BINARY_DIR}/gen/ui/${name}.h)
endforeach()

# One generated file per header, as in VLC's own build
foreach(source IN LISTS sources)
  if(source MATCHES "\\.hpp$")
    file(STRINGS ${source} found REGEX "Q_OBJECT" LIMIT_COUNT 1)
    if(found)
      list(APPEND classes ${source})
    endif()
  endif()
endforeach()
set(features ENABLE_SOUT ENABLE_VLM)   # as in Arch's build
qt_wrap_cpp(mocs ${classes} OPTIONS -DENABLE_SOUT -DENABLE_VLM)

add_library(qt_plugin MODULE ${sources} ${mocs} ${headers} ${qt}/vlc.qrc)
set_property(SOURCE ${headers} PROPERTY SKIP_AUTOGEN ON)
target_compile_definitions(qt_plugin PRIVATE ${features} HAVE_CONFIG_H __PLUGIN__ MODULE_STRING="qt" QT_USE_QSTRINGBUILDER QT_NO_CAST_FROM_BYTEARRAY QT_HAS_X11 QT_HAS_XCB _FILE_OFFSET_BITS=64 _REENTRANT _GNU_SOURCE)
target_include_directories(qt_plugin PRIVATE ${CMAKE_BINARY_DIR}/gen ${CMAKE_CURRENT_SOURCE_DIR} ${qt} ${VLC_SOURCE}/include)
target_link_libraries(qt_plugin PRIVATE Qt6::Core Qt6::Gui Qt6::Widgets Qt6::Svg Qt6::DBus KF6::WindowSystem PkgConfig::VLC PkgConfig::X11 Threads::Threads)
target_link_options(qt_plugin PRIVATE -Wl,--no-undefined)
install(TARGETS qt_plugin LIBRARY DESTINATION lib/vlc/plugins/gui)
