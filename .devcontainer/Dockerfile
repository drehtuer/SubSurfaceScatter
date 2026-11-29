# Dev container for cross-compiling SubSurfaceScatter (C++/DirectX 11) for
# Windows x64 on Linux, using clang-cl + lld-link against the MSVC CRT,
# the Windows SDK and the legacy DirectX SDK (June 2010, for D3DX11/DxErr).
#
# NOTE: Building this image downloads Microsoft's MSVC CRT + Windows SDK
# (via xwin, which accepts the Microsoft license on your behalf) and the
# DirectX SDK June 2010. By building it you accept the respective Microsoft
# license terms.

ARG BASE_IMAGE=mcr.microsoft.com/devcontainers/base:trixie

############################################################################
FROM ${BASE_IMAGE} AS base

ARG LLVM_VERSION=19
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      clang-${LLVM_VERSION} clang-tools-${LLVM_VERSION} clangd-${LLVM_VERSION} \
      lld-${LLVM_VERSION} llvm-${LLVM_VERSION} \
      cmake ninja-build python3 7zip curl ca-certificates xz-utils \
 && rm -rf /var/lib/apt/lists/* \
 && for tool in clang-cl clangd lld-link llvm-lib llvm-rc llvm-mt llvm-readobj llvm-objdump llvm-pdbutil; do \
      ln -sf "/usr/lib/llvm-${LLVM_VERSION}/bin/${tool}" "/usr/local/bin/${tool}"; \
      test -x "/usr/local/bin/${tool}" || { echo "missing ${tool} for LLVM ${LLVM_VERSION}"; exit 1; }; \
    done

############################################################################
# MSVC CRT/STL + Windows SDK headers and import libraries
FROM base AS xwin

ARG XWIN_VERSION=0.10.0
ARG XWIN_SHA256=d870eb4b2f390878af6da1ccd3cf321d22fcb72720984853b4be732ae597fc88
# Pinned so a rebuild doesn't silently pick up an STL that needs a newer clang
# (MSVC STL 14.44 requires clang >= 19). Bump together with LLVM_VERSION.
ARG MSVC_CRT_VERSION=14.44.17.14
ARG WINSDK_VERSION=10.0.26100
RUN set -eux; \
    cd /tmp; \
    curl -fsSLo xwin.tar.gz "https://github.com/Jake-Shadle/xwin/releases/download/${XWIN_VERSION}/xwin-${XWIN_VERSION}-x86_64-unknown-linux-musl.tar.gz"; \
    echo "${XWIN_SHA256}  xwin.tar.gz" | sha256sum -c -; \
    tar xzf xwin.tar.gz --strip-components=1 -C /usr/local/bin "xwin-${XWIN_VERSION}-x86_64-unknown-linux-musl/xwin"; \
    xwin --accept-license --arch x86_64 --cache-dir /tmp/xwin-cache \
         --manifest-version 17 --crt-version "${MSVC_CRT_VERSION}" --sdk-version "${WINSDK_VERSION}" \
         splat --output /opt/xwin; \
    rm -rf /tmp/xwin-cache /tmp/xwin.tar.gz

############################################################################
# Legacy DirectX SDK (June 2010): only D3DX*/DxErr headers + x64 libraries.
# The rest of its headers (d3d11.h, dxgi.h, ...) are outdated copies of what
# the Windows SDK provides and would shadow the newer versions.
FROM base AS dxsdk

ARG DXSDK_URL=https://download.microsoft.com/download/A/E/7/AE743F1F-632B-4809-87A9-AA1BB3458E31/DXSDK_Jun10.exe
ARG DXSDK_SHA256=705271dc83bfee54d9b94e028426e288d5f070784b7446d164f48ecfbb2a02cb
RUN set -eux; \
    cd /tmp; \
    curl -fsSLo dxsdk.exe "${DXSDK_URL}"; \
    echo "${DXSDK_SHA256}  dxsdk.exe" | sha256sum -c -; \
    7z x -y -bd -o/tmp/dx dxsdk.exe 'DXSDK/Include/*' 'DXSDK/Lib/x64/*' >/dev/null; \
    mkdir -p /opt/dxsdk/Include /opt/dxsdk/Lib; \
    find /tmp/dx/DXSDK/Include -maxdepth 1 -type f \( -iname 'd3dx*' -o -iname 'dxerr.h' \) \
      -exec cp {} /opt/dxsdk/Include/ \; ; \
    mv /tmp/dx/DXSDK/Lib/x64 /opt/dxsdk/Lib/x64; \
    rm -rf /tmp/dx /tmp/dxsdk.exe

############################################################################
# Boost (Filesystem is compiled, the rest is header-only), built with the
# cross toolchain so it matches the MSVC ABI and the /MD runtime.
FROM base AS boost

COPY --from=xwin /opt/xwin /opt/xwin
COPY toolchain/ /opt/toolchain/

ARG BOOST_VERSION=1.92.0
ARG BOOST_SHA256=9bed76128d4e46755dbe818487788c6fceb6f72b378f4daa49b7e1e600d9088d
RUN set -eux; \
    cd /tmp; \
    curl -fsSLo boost.tar.xz "https://github.com/boostorg/boost/releases/download/boost-${BOOST_VERSION}/boost-${BOOST_VERSION}-cmake.tar.xz"; \
    echo "${BOOST_SHA256}  boost.tar.xz" | sha256sum -c -; \
    tar xJf boost.tar.xz; \
    cmake -S "boost-${BOOST_VERSION}" -B boost-build -G Ninja -Wno-dev \
      -DCMAKE_TOOLCHAIN_FILE=/opt/toolchain/clang-cl-msvc.cmake \
      -DMSVC_CASE_SHIMS=OFF \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL \
      -DBUILD_SHARED_LIBS=OFF \
      -DBUILD_TESTING=OFF \
      -DBOOST_INCLUDE_LIBRARIES="filesystem;lexical_cast;math;algorithm" \
      -DCMAKE_INSTALL_PREFIX=/opt/boost; \
    cmake --build boost-build; \
    cmake --install boost-build; \
    rm -rf /tmp/boost*

############################################################################
FROM base

COPY --from=xwin  /opt/xwin  /opt/xwin
COPY --from=dxsdk /opt/dxsdk /opt/dxsdk
COPY --from=boost /opt/boost /opt/boost

ENV XWIN_DIR=/opt/xwin \
    DXSDK_DIR=/opt/dxsdk \
    BOOST_ROOT=/opt/boost
