#!/usr/bin/env bash
# Cross-compile SubSurfaceScatter for Windows x64 inside the dev container.
#
#   .devcontainer/build-windows.sh            optimized build -> SubSurfaceScatter/bin/Release
#   .devcontainer/build-windows.sh --debug    unoptimized     -> SubSurfaceScatter/bin/Debug
#   .devcontainer/build-windows.sh --clean    wipe the build dir first (combine with --debug)
#
# Copy the resulting bin/<Config> folder together with data/ and shaders/
# (same relative layout) to a Windows machine with the DirectX End-User
# Runtime (June 2010) and the VC++ 2015-2022 x64 redistributable installed.
set -euo pipefail

preset=windows-x64
clean=0
for arg in "$@"; do
  case "$arg" in
    --debug) preset=windows-x64-debug ;;
    --clean) clean=1 ;;
    -h|--help) sed -n '2,11p' "$0"; exit 0 ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../SubSurfaceScatter" && pwd)"
cd "$project_dir"

if [[ $clean == 1 ]]; then
  rm -rf "build/${preset}"
fi

cmake --preset "$preset"
cmake --build --preset "$preset"

out_dir="$(sed -n 's/^CMAKE_RUNTIME_OUTPUT_DIRECTORY:[A-Z]*=//p' "build/${preset}/CMakeCache.txt")"
cp -u extern/AntTweakBar/AntTweakBar64.dll "$out_dir/"

echo
echo "Windows binaries in ${out_dir#"$project_dir"/}:"
for f in "$out_dir"/*.exe "$out_dir"/*.dll; do
  imports="$(llvm-readobj --coff-imports "$f" | sed -n 's/^ *Name: //p' \
             | { grep -viE '^(api-ms-win-|kernel32|user32|gdi32|advapi32|shell32|ole32)' || true; } \
             | sort -u | tr '\n' ' ')"
  printf '  %-26s needs: %s\n' "$(basename "$f")" "$imports"
done
