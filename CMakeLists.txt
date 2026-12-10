# BindingRideAlong - SKSE plugin for the Binding addon "Ride Along":
# the dom rides on the player's horse. Project name == DLL file name.

cmake_minimum_required(VERSION 3.21)

project(BindingRideAlong VERSION 0.1.0 LANGUAGES CXX)

find_package(CommonLibSSE CONFIG REQUIRED)

add_commonlibsse_plugin(${PROJECT_NAME} SOURCES
    src/main.cpp
    src/RideAlong.cpp
    src/Papyrus.cpp
)
target_include_directories(${PROJECT_NAME} PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}")
target_compile_features(${PROJECT_NAME} PRIVATE cxx_std_23)
target_precompile_headers(${PROJECT_NAME} PRIVATE PCH.h)
target_compile_definitions(${PROJECT_NAME} PRIVATE PLUGIN_VERSION_STRING="${PROJECT_VERSION}")

# Optional deploy: -DDEPLOY_FOLDER=<mod folder> copies the DLL to <mod>/SKSE/Plugins.
if(DEFINED DEPLOY_FOLDER)
    add_custom_command(
        TARGET "${PROJECT_NAME}"
        POST_BUILD
        COMMAND "${CMAKE_COMMAND}" -E make_directory "${DEPLOY_FOLDER}/SKSE/Plugins"
        COMMAND "${CMAKE_COMMAND}" -E copy_if_different "$<TARGET_FILE:${PROJECT_NAME}>" "${DEPLOY_FOLDER}/SKSE/Plugins/$<TARGET_FILE_NAME:${PROJECT_NAME}>"
        VERBATIM
    )
endif()
