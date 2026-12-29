# The Flutter tooling requires that developers have a version of Visual Studio
# installed that includes CMake 3.14 or later. You should not increase this
# version, as doing so will cause the plugin to fail to compile for some
# customers of the plugin.
cmake_minimum_required(VERSION 3.14)

# Project-level configuration.
set(PROJECT_NAME "webview_win_floating")
project(${PROJECT_NAME} LANGUAGES CXX)

# This value is used when generating builds using this plugin, so it must
# not be changed
set(PLUGIN_NAME "webview_win_floating_plugin")


# Mousumi change: fetch the two SDK packages at configure time with a pinned hash and link
# them directly. The original used NuGet .targets files, which only MSBuild understands.
function(fetch_nupkg NAME VERSION SHA256)
  set(OUT "${CMAKE_BINARY_DIR}/packages/${NAME}")
  if(NOT EXISTS "${OUT}/.done-${VERSION}")
    set(ARCHIVE "${CMAKE_BINARY_DIR}/packages/${NAME}.${VERSION}.zip")
    file(DOWNLOAD "https://api.nuget.org/v3-flatcontainer/${NAME}/${VERSION}/${NAME}.${VERSION}.nupkg"
      "${ARCHIVE}" EXPECTED_HASH SHA256=${SHA256} TLS_VERIFY ON)
    file(ARCHIVE_EXTRACT INPUT "${ARCHIVE}" DESTINATION "${OUT}")
    file(WRITE "${OUT}/.done-${VERSION}" "")
  endif()
endfunction()
fetch_nupkg(microsoft.web.webview2 1.0.1418.22 51d2ef56196e2a9d768a6843385bcb9c6baf9ed34b2603ddb074fb4995543a99)
fetch_nupkg(microsoft.windows.implementationlibrary 1.0.220914.1 b6b1d55bc8df309105cd7733fd200cccc678d703b61b31398a63a146a7148b09)
set(WEBVIEW2_DIR "${CMAKE_BINARY_DIR}/packages/microsoft.web.webview2/build/native")
set(WIL_DIR "${CMAKE_BINARY_DIR}/packages/microsoft.windows.implementationlibrary/include")


# Any new source files that you add to the plugin should be added here.
list(APPEND PLUGIN_SOURCES
  "webview_win_floating_plugin.cpp"
  "webview_win_floating_plugin.h"
)

# Define the plugin library target. Its name must not be changed (see comment
# on PLUGIN_NAME above).
add_library(${PLUGIN_NAME} SHARED
  "include/webview_win_floating/webview_win_floating_plugin_c_api.h"
  "webview_win_floating_plugin_c_api.cpp"
  ${PLUGIN_SOURCES}
  "my_webview.cpp" #Jacky
)

# Apply a standard set of build settings that are configured in the
# application-level CMakeLists.txt. This can be removed for plugins that want
# full control over build settings.
apply_standard_settings(${PLUGIN_NAME})

target_include_directories(${PLUGIN_NAME} PRIVATE "${WEBVIEW2_DIR}/include" "${WIL_DIR}")
target_link_libraries(${PLUGIN_NAME} PRIVATE "${WEBVIEW2_DIR}/x64/WebView2LoaderStatic.lib" version shlwapi)

# Symbols are hidden by default to reduce the chance of accidental conflicts
# between plugins. This should not be removed; any symbols that should be
# exported should be explicitly exported with the FLUTTER_PLUGIN_EXPORT macro.
set_target_properties(${PLUGIN_NAME} PROPERTIES
  CXX_VISIBILITY_PRESET hidden)
target_compile_definitions(${PLUGIN_NAME} PRIVATE FLUTTER_PLUGIN_IMPL)

# Source include directories and library dependencies. Add any plugin-specific
# dependencies here.
target_include_directories(${PLUGIN_NAME} INTERFACE
  "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE flutter flutter_wrapper_plugin)

# List of absolute paths to libraries that should be bundled with the plugin.
# This list could contain prebuilt libraries, or libraries created by an
# external build triggered from this build file.
set(webview_win_floating_bundled_libraries
  ""
  PARENT_SCOPE
)
