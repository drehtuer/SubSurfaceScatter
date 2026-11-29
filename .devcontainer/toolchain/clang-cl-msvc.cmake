# CMake toolchain: cross-compile for Windows x64 (MSVC ABI) on Linux.
#
#   compiler : clang-cl   (MSVC-compatible clang driver)
#   linker   : lld-link
#   CRT/SDK  : MSVC CRT + Windows SDK, downloaded by xwin   ($XWIN_DIR,  default /opt/xwin)
#   optional : legacy DirectX SDK June 2010 (D3DX/DxErr)    ($DXSDK_DIR, default /opt/dxsdk)
#              Boost built for this toolchain               ($BOOST_ROOT, default /opt/boost)
#
# Options (cache variables):
#   MSVC_CASE_SHIMS  ON: generate symlinks so Windows-style #include spellings
#                    (e.g. <D3D11.h> for d3d11.h) resolve on a case-sensitive FS.

set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_VERSION 10.0)
set(CMAKE_SYSTEM_PROCESSOR AMD64)

macro(_msvc_env_or_default _var _default)
  if(DEFINED ENV{${_var}} AND NOT "$ENV{${_var}}" STREQUAL "")
    set(${_var} "$ENV{${_var}}")
  else()
    set(${_var} "${_default}")
  endif()
endmacro()
_msvc_env_or_default(XWIN_DIR   /opt/xwin)
_msvc_env_or_default(DXSDK_DIR  /opt/dxsdk)
_msvc_env_or_default(BOOST_ROOT /opt/boost)

set(CMAKE_C_COMPILER   clang-cl)
set(CMAKE_CXX_COMPILER clang-cl)
set(CMAKE_C_COMPILER_TARGET   x86_64-pc-windows-msvc)
set(CMAKE_CXX_COMPILER_TARGET x86_64-pc-windows-msvc)
# Announce the MSVC version matching the xwin CRT headers (default would be 19.33).
set(MSVC_COMPAT_VERSION 19.44 CACHE STRING "Value for clang-cl -fms-compatibility-version")
# xwin ships only the release CRT (msvcrt.lib, not msvcrtd.lib), so CMake's
# compiler checks must not build with the debug runtime.
set(CMAKE_TRY_COMPILE_CONFIGURATION Release)
set(CMAKE_LINKER      lld-link)
set(CMAKE_AR          llvm-lib)
set(CMAKE_RC_COMPILER llvm-rc)
set(CMAKE_MT          llvm-mt)

# --- include paths ----------------------------------------------------------
set(_msvc_sys_includes
  "${XWIN_DIR}/crt/include"
  "${XWIN_DIR}/sdk/include/ucrt"
  "${XWIN_DIR}/sdk/include/um"
  "${XWIN_DIR}/sdk/include/shared"
  "${XWIN_DIR}/sdk/include/winrt")

option(MSVC_CASE_SHIMS "Create case-insensitive #include shims" ON)
get_property(_msvc_in_try_compile GLOBAL PROPERTY IN_TRY_COMPILE)
set(_msvc_shim_dir "${CMAKE_BINARY_DIR}/case-shims")
if(MSVC_CASE_SHIMS AND NOT _msvc_in_try_compile)
  find_program(_py NAMES python3 python REQUIRED)
  set(_msvc_scan "${CMAKE_SOURCE_DIR}")
  if(EXISTS "${DXSDK_DIR}/Include")
    list(APPEND _msvc_scan "${DXSDK_DIR}/Include")
  endif()
  execute_process(
    COMMAND "${_py}" "${CMAKE_CURRENT_LIST_DIR}/case_shims.py" "${_msvc_shim_dir}"
            --search "${DXSDK_DIR}/Include" ${_msvc_sys_includes}
            --scan ${_msvc_scan}
    RESULT_VARIABLE _msvc_shim_result)
  if(NOT _msvc_shim_result EQUAL 0)
    message(FATAL_ERROR "case_shims.py failed (${_msvc_shim_result})")
  endif()
endif()

# MSVC accepts `&Temporary()` (C4238, a level-4 warning); clang-cl supports the
# same extension but makes it an error by default. Keep it a warning.
set(_msvc_flags "-fms-compatibility-version=${MSVC_COMPAT_VERSION} -Wno-error=address-of-temporary")
foreach(_dir IN LISTS _msvc_sys_includes)
  string(APPEND _msvc_flags " /imsvc\"${_dir}\"")
endforeach()
if(MSVC_CASE_SHIMS)
  # searched after the system dirs, so it only ever fills gaps
  string(APPEND _msvc_flags " /imsvc\"${_msvc_shim_dir}\"")
endif()

set(CMAKE_C_FLAGS_INIT   "${_msvc_flags}")
set(CMAKE_CXX_FLAGS_INIT "${_msvc_flags}")
set(CMAKE_RC_FLAGS_INIT  "/I\"${XWIN_DIR}/sdk/include/um\" /I\"${XWIN_DIR}/sdk/include/shared\"")

# --- library paths ----------------------------------------------------------
set(_msvc_link_flags
  "/libpath:\"${XWIN_DIR}/crt/lib/x86_64\" /libpath:\"${XWIN_DIR}/sdk/lib/um/x86_64\" /libpath:\"${XWIN_DIR}/sdk/lib/ucrt/x86_64\"")
# Static libraries built with pre-2015 MSVC (e.g. the DirectX SDK's DxErr.lib)
# reference printf-family symbols that moved into this compatibility library.
string(APPEND _msvc_link_flags " legacy_stdio_definitions.lib")
if(EXISTS "${BOOST_ROOT}/lib")
  # Boost auto-linking (#pragma comment(lib, ...)) finds its libraries here
  string(APPEND _msvc_link_flags " /libpath:\"${BOOST_ROOT}/lib\"")
endif()
set(CMAKE_EXE_LINKER_FLAGS_INIT    "${_msvc_link_flags}")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "${_msvc_link_flags}")
set(CMAKE_MODULE_LINKER_FLAGS_INIT "${_msvc_link_flags}")

# Let find_package(Boost) locate the cross-built Boost.
list(APPEND CMAKE_PREFIX_PATH "${BOOST_ROOT}")
