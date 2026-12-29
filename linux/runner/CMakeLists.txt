# This file is managed by flutter tools, do not edit.
cmake_minimum_required(VERSION 3.10)

set(RUNNER_BINARY_NAME "shadowchat_zero_max")
set(RUNNER_BINARY_DIR "${CMAKE_BINARY_DIR}/intermediates_do_not_run")

# Run the Flutter tool first to generate the forwarders, and fail if it doesn't exist.
if(NOT EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/../flutter/generated_plugin_registrant.cc")
  message(FATAL_ERROR "The generated_plugin_registrant.cc file is missing. Run 'flutter pub get' to generate it.")
endif()

add_executable(${RUNNER_BINARY_NAME}
  "../main.cc"
  "../my_application.cc"
  "../flutter/generated_plugin_registrant.cc"
)

# Apply the standard settings from the parent. (see: CMakeLists.txt)
apply_standard_settings(${RUNNER_BINARY_NAME})

target_link_libraries(${RUNNER_BINARY_NAME} PRIVATE flutter)
target_link_libraries(${RUNNER_BINARY_NAME} PRIVATE PkgConfig::GTK)

# Generated plugin build rules, which manage building the plugins and adding them to the application.
include(../flutter/generated_plugins.cmake)

set_target_properties(${RUNNER_BINARY_NAME}
  PROPERTIES
  RUNTIME_OUTPUT_DIRECTORY "${RUNNER_BINARY_DIR}"
)
