cmake_minimum_required(VERSION 3.24)
project(shared_character_editor LANGUAGES NONE)
# Runtime C++ in src/ is built by Defold's extension server. This target rebuilds
# the Java resource builder; the checked-in plugin JAR allows normal editor builds.
set(DEFOLD_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../../../Defold" CACHE PATH "Defold installation")
set(ECJ_JAR "${CMAKE_CURRENT_SOURCE_DIR}/../detour/.build/dependencies/cmake-tools/ecj-3.43.0.jar" CACHE FILEPATH "Eclipse Java compiler 3.43 or later")
file(READ "${DEFOLD_DIR}/config" config)
string(REGEX MATCH "editor_sha1[ \t]*=[ \t]*([a-fA-F0-9]+)" ignored "${config}")
set(editor_api "${DEFOLD_DIR}/packages/defold-${CMAKE_MATCH_1}.jar")
string(REGEX MATCH "jdk[ \t]*=[^\r\n]*/packages/([^\r\n]+)" ignored "${config}")
string(STRIP "${CMAKE_MATCH_1}" jdk_name)
file(GLOB jbrs "$ENV{ProgramFiles}/JetBrains/CLion*/jbr/bin")
find_program(PLUGIN_JAVA java HINTS "$ENV{JAVA_HOME}/bin" ${jbrs} REQUIRED)
if(NOT EXISTS "${ECJ_JAR}")
  message(FATAL_ERROR "Set ECJ_JAR to an installed Eclipse compiler JAR.")
endif()
set(source "${CMAKE_CURRENT_SOURCE_DIR}/source/editor/com/dynamo/bob/pipeline/SharedCharacterBuilder.java")
set(plugin "${CMAKE_CURRENT_SOURCE_DIR}/plugins/share/shared-character.jar")
add_custom_command(OUTPUT "${plugin}"
  COMMAND "${CMAKE_COMMAND}" -E make_directory "${CMAKE_CURRENT_BINARY_DIR}/classes" "${CMAKE_CURRENT_SOURCE_DIR}/plugins/share"
  COMMAND "${PLUGIN_JAVA}" -jar "${ECJ_JAR}" -21 -cp "${editor_api}" -d "${CMAKE_CURRENT_BINARY_DIR}/classes" "${source}"
  COMMAND "${DEFOLD_DIR}/packages/${jdk_name}/bin/jar.exe" cf "${plugin}" -C "${CMAKE_CURRENT_BINARY_DIR}/classes" .
  DEPENDS "${source}" "${editor_api}" VERBATIM)
add_custom_target(shared_character_plugin ALL DEPENDS "${plugin}")
