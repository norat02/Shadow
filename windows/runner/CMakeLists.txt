cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

add_executable(shadowchat_zero_max WIN32
  "flutter_window.cpp"
  "main.cpp"
  "utils.cpp"
  "win32_window.cpp"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
  "Runner.rc"
  "runner.exe.manifest"
)

apply_standard_settings(shadowchat_zero_max)

target_compile_definitions(shadowchat_zero_max PRIVATE "FLUTTER_VERSION=\"1.0.0\"")
target_compile_definitions(shadowchat_zero_max PRIVATE "NOMINMAX")

target_link_libraries(shadowchat_zero_max PRIVATE flutter flutter_wrapper_app)
target_link_libraries(shadowchat_zero_max PRIVATE "dwmapi.lib")
target_include_directories(shadowchat_zero_max PRIVATE "${CMAKE_SOURCE_DIR}")

add_dependencies(shadowchat_zero_max flutter_assemble)
