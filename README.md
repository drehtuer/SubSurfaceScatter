# Subsurface scattering
Subsurface scattering application developed for my diploma thesis 2012 

## Cross-compiling for Windows on Linux

`.devcontainer/` contains a dev container (VS Code "Reopen in Container", or
`devcontainer up`) that builds the Windows x64 binaries with clang-cl/lld-link
against the MSVC CRT, the Windows SDK and the DirectX SDK (June 2010).
Building the container image downloads these from Microsoft and accepts their
license terms.

Inside the container:

    .devcontainer/build-windows.sh           # optimized -> SubSurfaceScatter/bin/Release
    .devcontainer/build-windows.sh --debug   # unoptimized -> SubSurfaceScatter/bin/Debug

or use the CMake presets in `SubSurfaceScatter/CMakePresets.json`.

To run the result on Windows, copy `bin/<Config>`, `data/` and `shaders/` with
the same relative layout (the program loads `../../data` and `../../shaders`)
and install the DirectX End-User Runtime (June 2010, provides `d3dx11_43.dll`,
`d3dx10_43.dll`, `xinput1_3.dll`) and the Visual C++ 2015-2022 x64
redistributable.
