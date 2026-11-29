# syntax=docker/dockerfile:1.7

ARG UBUNTU_VERSION=26.04
ARG PREFIX=/opt/streamer-runtime
ARG GSTREAMER_VERSION=1.28.2
ARG LIBWPE_VERSION=1.16.2
ARG WPEBACKEND_FDO_VERSION=1.16.1
ARG WPEWEBKIT_VERSION=2.50.2
ARG ROCKCHIP_MPP_COMMIT=c08762ebfadeb4e986d2fed993bc7a54862d3ebe
ARG GSTREAMER_ROCKCHIP_COMMIT=1bfbba0a70ec399e3364d399b3b70691f08f52fb

# The official GCC AArch64 artifact matches the library qualified on RK3588.
FROM ubuntu:${UBUNTU_VERSION} AS source-build-librga

ARG PREFIX
ARG TARGETARCH
ARG LIBRGA_COMMIT=2b32edcb97b601b25683e2941d888c8515da6d55
ARG LIBRGA_SHA256=e150bda757fb5e8a649c429ec7cabaf851aa2a3be554ed494d5519e8790d943b
ARG LIBRGA_LICENSE_SHA256=58f1fdcee3211f839f749c1ed97ca87fd56d9d01d729bb74241eca9e2ac710bc

RUN test "${TARGETARCH}" = arm64 \
    && apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl gcc libc6-dev libstdc++6 \
    && rm -rf /var/lib/apt/lists/*

COPY scripts/verify-librga.c /tmp/verify-librga.c

RUN mkdir -p "${PREFIX}/lib" "${PREFIX}/bin" "${PREFIX}/share/licenses/librga" \
    && curl -fsSL "https://raw.githubusercontent.com/airockchip/librga/${LIBRGA_COMMIT}/libs/Linux/gcc-aarch64/librga.so" \
        -o "${PREFIX}/lib/librga.so" \
    && echo "${LIBRGA_SHA256}  ${PREFIX}/lib/librga.so" | sha256sum -c - \
    && curl -fsSL "https://raw.githubusercontent.com/airockchip/librga/${LIBRGA_COMMIT}/COPYING" \
        -o "${PREFIX}/share/licenses/librga/COPYING" \
    && echo "${LIBRGA_LICENSE_SHA256}  ${PREFIX}/share/licenses/librga/COPYING" | sha256sum -c - \
    && printf 'commit=%s\nsha256=%s\nartifact=libs/Linux/gcc-aarch64/librga.so\n' \
        "${LIBRGA_COMMIT}" "${LIBRGA_SHA256}" > "${PREFIX}/share/licenses/librga/provenance" \
    && gcc -O2 -Wall -Wextra -Werror /tmp/verify-librga.c -ldl -o "${PREFIX}/bin/verify-librga" \
    && LD_LIBRARY_PATH="${PREFIX}/lib" "${PREFIX}/bin/verify-librga"

FROM ubuntu:${UBUNTU_VERSION} AS source-build-common

ARG PREFIX
ARG GSTREAMER_VERSION
ARG LIBWPE_VERSION
ARG WPEBACKEND_FDO_VERSION
ARG WPEWEBKIT_VERSION
ARG BUILD_JOBS=2

ENV DEBIAN_FRONTEND=noninteractive
ENV PREFIX=${PREFIX}
ENV PATH=${PREFIX}/bin:${PATH}
ENV PKG_CONFIG_PATH=${PREFIX}/lib/pkgconfig:${PREFIX}/share/pkgconfig
ENV LD_LIBRARY_PATH=${PREFIX}/lib

RUN apt-get update && apt-get install -y --no-install-recommends \
    bison \
    build-essential \
    ca-certificates \
    cmake \
    curl \
    flex \
    gperf \
    libavif-dev \
    libavcodec-dev \
    libavfilter-dev \
    libavformat-dev \
    libavutil-dev \
    libcairo2-dev \
    libdrm-dev \
    libegl1-mesa-dev \
    libepoxy-dev \
    libfontconfig-dev \
    libfreetype-dev \
    libgbm-dev \
    libgles-dev \
    libglib2.0-dev \
    libgcrypt20-dev \
    libgudev-1.0-dev \
    libharfbuzz-dev \
    libicu-dev \
    libinput-dev \
    libjpeg-dev \
    libjxl-dev \
    liblcms2-dev \
    libopenjp2-7-dev \
    liborc-0.4-dev \
    libopus-dev \
    libpng-dev \
    libsoup-3.0-dev \
    libseccomp-dev \
    libsrt-gnutls-dev \
    libsqlite3-dev \
    libswresample-dev \
    libswscale-dev \
    libsystemd-dev \
    libudev-dev \
    libtasn1-6-dev \
    libva-dev \
    libwayland-dev \
    libwebp-dev \
    libwoff-dev \
    libx264-dev \
    libx265-dev \
    libxkbcommon-dev \
    libxml2-dev \
    libxslt1-dev \
    meson \
    ninja-build \
    pkg-config \
    python3 \
    ruby-dev \
    unifdef \
    wayland-protocols \
    xz-utils \
    zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /tmp/build

RUN curl -fsSL "https://wpewebkit.org/releases/libwpe-${LIBWPE_VERSION}.tar.xz" \
    | tar -xJ --strip-components=1 \
    && meson setup build . \
        --prefix=${PREFIX} \
        --libdir=lib \
        --buildtype=release \
    && meson compile -C build -j "${BUILD_JOBS}" \
    && meson install -C build \
    && rm -rf /tmp/build/*

RUN curl -fsSL "https://wpewebkit.org/releases/wpebackend-fdo-${WPEBACKEND_FDO_VERSION}.tar.xz" \
    | tar -xJ --strip-components=1 \
    && meson setup build . \
        --prefix=${PREFIX} \
        --libdir=lib \
        --buildtype=release \
    && meson compile -C build -j "${BUILD_JOBS}" \
    && meson install -C build \
    && rm -rf /tmp/build/*

RUN curl -fsSL "https://gstreamer.freedesktop.org/src/gstreamer/gstreamer-${GSTREAMER_VERSION}.tar.xz" \
    | tar -xJ --strip-components=1 \
    && meson setup build . \
        --prefix=${PREFIX} \
        --libdir=lib \
        --buildtype=release \
        -Ddoc=disabled \
        -Dexamples=disabled \
        -Dnls=disabled \
        -Dtests=disabled \
    && meson compile -C build -j "${BUILD_JOBS}" \
    && meson install -C build \
    && rm -rf /tmp/build/*

RUN curl -fsSL "https://gstreamer.freedesktop.org/src/gst-plugins-base/gst-plugins-base-${GSTREAMER_VERSION}.tar.xz" \
    | tar -xJ --strip-components=1 \
    && meson setup build . \
        --prefix=${PREFIX} \
        --libdir=lib \
        --buildtype=release \
        -Ddoc=disabled \
        -Dexamples=disabled \
        -Dgl=enabled \
        -Dintrospection=disabled \
        -Dnls=disabled \
        -Dtests=disabled \
    && meson compile -C build -j "${BUILD_JOBS}" \
    && meson install -C build \
    && rm -rf /tmp/build/*

# WebKit media support needs GStreamer core/base and MPEG-TS development libraries.
# Build the WPE plugins after WebKit below, once its headers are available.
RUN curl -fsSL "https://gstreamer.freedesktop.org/src/gst-plugins-bad/gst-plugins-bad-${GSTREAMER_VERSION}.tar.xz" \
    | tar -xJ --strip-components=1 \
    && meson setup build . \
        --prefix=${PREFIX} \
        --libdir=lib \
        --buildtype=release \
        -Dauto_features=disabled \
        -Ddoc=disabled \
        -Dexamples=disabled \
        -Dintrospection=disabled \
        -Dnls=disabled \
        -Dtests=disabled \
    && meson compile -C build -j "${BUILD_JOBS}" \
    && meson install -C build \
    && rm -rf /tmp/build/*

ARG TARGETARCH
COPY patches/webkit-gstreamer-gl-include.patch /tmp/webkit-gstreamer-gl-include.patch
COPY patches/webkit-webaudio-dispatch-lock.patch /tmp/webkit-webaudio-dispatch-lock.patch
COPY patches/webkit-html-media-loop.patch /tmp/webkit-html-media-loop.patch
ARG WEBKIT_BUILD_JOBS
RUN --mount=type=cache,id=webkit-${WPEWEBKIT_VERSION}-${TARGETARCH},target=/tmp/webkit,sharing=locked \
    cd /tmp/webkit \
    && if [ ! -f .source-ready ]; then \
        curl -fsSL "https://wpewebkit.org/releases/wpewebkit-${WPEWEBKIT_VERSION}.tar.xz" \
            | tar -xJ --strip-components=1 \
        && touch .source-ready; \
    fi \
    && if ! patch -p1 -R --dry-run < /tmp/webkit-gstreamer-gl-include.patch >/dev/null 2>&1; then \
        patch -p1 < /tmp/webkit-gstreamer-gl-include.patch; \
    fi \
    && if ! patch -p1 -R --dry-run < /tmp/webkit-webaudio-dispatch-lock.patch >/dev/null 2>&1; then \
        patch -p1 < /tmp/webkit-webaudio-dispatch-lock.patch; \
    fi \
    && if ! patch -p1 -R --dry-run < /tmp/webkit-html-media-loop.patch >/dev/null 2>&1; then \
        patch -p1 < /tmp/webkit-html-media-loop.patch; \
    fi \
    && cmake -S . -B build -GNinja \
        -DPORT=WPE \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX=${PREFIX} \
        -DENABLE_ACCESSIBILITY=OFF \
        -DENABLE_BUBBLEWRAP_SANDBOX=OFF \
        -DENABLE_DOCUMENTATION=OFF \
        -DENABLE_GAMEPAD=OFF \
        -DENABLE_WPE_PLATFORM=ON \
        -DENABLE_INTROSPECTION=OFF \
        -DENABLE_MEDIA_SOURCE=OFF \
        -DENABLE_MEDIA_STREAM=OFF \
        -DENABLE_MINIBROWSER=OFF \
        -DENABLE_SPEECH_SYNTHESIS=OFF \
        -DENABLE_VIDEO=ON \
        -DENABLE_WEB_AUDIO=ON \
        -DENABLE_WEB_CODECS=OFF \
        -DENABLE_WEBGL=ON \
        -DENABLE_WEBGPU=OFF \
        -DENABLE_WEBDRIVER=OFF \
        -DENABLE_WEB_RTC=OFF \
        -DENABLE_WEBXR=OFF \
        -DUSE_ATK=OFF \
        -DUSE_LIBBACKTRACE=OFF \
    && cmake --build build --target install --parallel "${WEBKIT_BUILD_JOBS:-${BUILD_JOBS}}"

RUN curl -fsSL "https://gstreamer.freedesktop.org/src/gst-plugins-good/gst-plugins-good-${GSTREAMER_VERSION}.tar.xz" \
    | tar -xJ --strip-components=1 \
    && meson setup build . \
        --prefix=${PREFIX} \
        --libdir=lib \
        --buildtype=release \
        -Dauto_features=disabled \
        -Dadaptivedemux2=enabled \
        -Daudioparsers=enabled \
        -Dautodetect=enabled \
        -Ddoc=disabled \
        -Dexamples=disabled \
        -Dflv=enabled \
        -Dhls-crypto=libgcrypt \
        -Disomp4=enabled \
        -Dlaw=enabled \
        -Dmatroska=enabled \
        -Dwavparse=enabled \
        -Dnls=disabled \
        -Drtp=enabled \
        -Drtpmanager=enabled \
        -Drtsp=enabled \
        -Dsoup=enabled \
        -Dtests=disabled \
        -Dudp=enabled \
    && meson compile -C build -j "${BUILD_JOBS}" \
    && meson install -C build \
    && rm -rf /tmp/build/*

RUN curl -fsSL "https://gstreamer.freedesktop.org/src/gst-plugins-ugly/gst-plugins-ugly-${GSTREAMER_VERSION}.tar.xz" \
    | tar -xJ --strip-components=1 \
    && meson setup build . \
        --prefix=${PREFIX} \
        --libdir=lib \
        --buildtype=release \
        -Dauto_features=disabled \
        -Ddoc=disabled \
        -Dgpl=enabled \
        -Dnls=disabled \
        -Dtests=disabled \
        -Dx264=enabled \
    && meson compile -C build -j "${BUILD_JOBS}" \
    && meson install -C build \
    && rm -rf /tmp/build/*

RUN curl -fsSL "https://gstreamer.freedesktop.org/src/gst-libav/gst-libav-${GSTREAMER_VERSION}.tar.xz" \
    | tar -xJ --strip-components=1 \
    && meson setup build . \
        --prefix=${PREFIX} \
        --libdir=lib \
        --buildtype=release \
        -Ddoc=disabled \
        -Dtests=disabled \
    && meson compile -C build -j "${BUILD_JOBS}" \
    && meson install -C build \
    && rm -rf /tmp/build/*

COPY scripts/verify-webpage-audio.c /tmp/verify-webpage-audio.c
RUN cc -O2 -Wall -Wextra -Werror /tmp/verify-webpage-audio.c \
        $(pkg-config --cflags --libs gstreamer-1.0) -lm \
        -o "${PREFIX}/bin/verify-webpage-audio"

COPY patches/wpe-shm-owned-frames.patch /tmp/wpe-shm-owned-frames.patch
COPY patches/wpe-explicit-network-session.patch /tmp/wpe-explicit-network-session.patch
COPY patches/wpe-enable-autoplay.patch /tmp/wpe-enable-autoplay.patch
COPY patches/wpe-per-view-audio-context.patch /tmp/wpe-per-view-audio-context.patch

FROM source-build-common AS source-build-amd64

ARG PREFIX
ARG GSTREAMER_VERSION
ARG TARGETARCH

RUN test "${TARGETARCH}" = amd64 \
    && curl -fsSL "https://gstreamer.freedesktop.org/src/gst-plugins-bad/gst-plugins-bad-${GSTREAMER_VERSION}.tar.xz" \
    | tar -xJ --strip-components=1 \
    && patch -p1 < /tmp/wpe-shm-owned-frames.patch \
    && patch -p1 < /tmp/wpe-explicit-network-session.patch \
    && patch -p1 < /tmp/wpe-enable-autoplay.patch \
    && patch -p1 < /tmp/wpe-per-view-audio-context.patch \
    && meson setup build . \
        --prefix=${PREFIX} \
        --libdir=lib \
        --buildtype=release \
        -Dauto_features=disabled \
        -Dcodectimestamper=enabled \
        -Ddoc=disabled \
        -Dexamples=disabled \
        -Dgl=enabled \
        -Dgpl=enabled \
        -Dhls=enabled \
        -Dhls-crypto=libgcrypt \
        -Dintrospection=disabled \
        -Dmpegtsdemux=enabled \
        -Dmpegtsmux=enabled \
        -Dnls=disabled \
        -Dnvcodec=enabled \
        -Dopus=enabled \
        -Dqsv=enabled \
        -Drtmp2=enabled \
        -Dsrt=enabled \
        -Dtests=disabled \
        -Dudev=enabled \
        -Dva=enabled \
        -Dvideoparsers=enabled \
        -Dwpe=enabled \
        -Dwpe_api=2.0 \
        -Dwpe2=enabled \
        -Dx265=enabled \
    && meson compile -C build -j "${BUILD_JOBS}" \
    && meson install -C build \
    && rm -rf /tmp/build/*

FROM source-build-common AS source-build-rockchip

ARG PREFIX
ARG GSTREAMER_VERSION
ARG ROCKCHIP_MPP_COMMIT
ARG GSTREAMER_ROCKCHIP_COMMIT
ARG TARGETARCH

RUN test "${TARGETARCH}" = arm64 \
    && curl -fsSL "https://gstreamer.freedesktop.org/src/gst-plugins-bad/gst-plugins-bad-${GSTREAMER_VERSION}.tar.xz" \
    | tar -xJ --strip-components=1 \
    && patch -p1 < /tmp/wpe-shm-owned-frames.patch \
    && patch -p1 < /tmp/wpe-explicit-network-session.patch \
    && patch -p1 < /tmp/wpe-enable-autoplay.patch \
    && patch -p1 < /tmp/wpe-per-view-audio-context.patch \
    && meson setup build . \
        --prefix=${PREFIX} \
        --libdir=lib \
        --buildtype=release \
        -Dauto_features=disabled \
        -Dcodectimestamper=enabled \
        -Ddoc=disabled \
        -Dexamples=disabled \
        -Dgl=enabled \
        -Dgpl=enabled \
        -Dhls=enabled \
        -Dhls-crypto=libgcrypt \
        -Dintrospection=disabled \
        -Dmpegtsdemux=enabled \
        -Dmpegtsmux=enabled \
        -Dnls=disabled \
        -Dnvcodec=disabled \
        -Dopus=enabled \
        -Dqsv=disabled \
        -Drtmp2=enabled \
        -Dsrt=enabled \
        -Dtests=disabled \
        -Dudev=enabled \
        -Dva=enabled \
        -Dvideoparsers=enabled \
        -Dwpe=enabled \
        -Dwpe_api=2.0 \
        -Dwpe2=enabled \
        -Dx265=enabled \
    && meson compile -C build -j "${BUILD_JOBS}" \
    && meson install -C build \
    && rm -rf /tmp/build/*

RUN curl -fsSL "https://github.com/rockchip-linux/mpp/archive/${ROCKCHIP_MPP_COMMIT}.tar.gz" \
    | tar -xz --strip-components=1 \
    && cmake -S . -B build -GNinja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX=${PREFIX} \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DBUILD_SHARED_LIBS=ON \
        -DBUILD_TEST=OFF \
    && cmake --build build --parallel "${BUILD_JOBS}" \
    && cmake --install build \
    && rm -rf /tmp/build/*

# The archive has no Git metadata, but its Meson setup installs a hook.
RUN curl -fsSL "https://github.com/yanyitech/gstreamer-rockchip/archive/${GSTREAMER_ROCKCHIP_COMMIT}.tar.gz" \
    | tar -xz --strip-components=1 \
    && mkdir -p .git/hooks \
    && meson setup build . \
        --prefix=${PREFIX} \
        --libdir=lib \
        --buildtype=release \
        -Dkmssrc=disabled \
        -Drga=disabled \
        -Drkximage=disabled \
        -Drockchipmpp=enabled \
        -Dvpxalphadec=disabled \
    && meson compile -C build -j "${BUILD_JOBS}" \
    && meson install -C build \
    && rm -rf /tmp/build/*

FROM ubuntu:${UBUNTU_VERSION} AS runtime-common

ARG PREFIX

ENV DEBIAN_FRONTEND=noninteractive
ENV PATH=${PREFIX}/bin:${PATH}
ENV LD_LIBRARY_PATH=${PREFIX}/lib
ENV GST_PLUGIN_SYSTEM_PATH=${PREFIX}/lib/gstreamer-1.0
ENV GST_PLUGIN_SCANNER=${PREFIX}/libexec/gstreamer-1.0/gst-plugin-scanner

RUN apt-get update && apt-get install -y --no-install-recommends \
    bubblewrap \
    ca-certificates \
    fonts-dejavu-core \
    libavif16 \
    libavcodec62 \
    libavfilter11 \
    libavformat62 \
    libavutil60 \
    libcairo2 \
    libdrm2 \
    libegl1 \
    libepoxy0 \
    libfontconfig1 \
    libfreetype6 \
    libgbm1 \
    libgcrypt20 \
    libgpg-error0 \
    glib-networking \
    libgl1-mesa-dri \
    libgles2 \
    libglib2.0-0t64 \
    libglx-mesa0 \
    libgudev-1.0-0 \
    libharfbuzz-icu0 \
    libharfbuzz0b \
    libicu78 \
    libinput10 \
    libjpeg-turbo8 \
    libjxl0.11 \
    liblcms2-2 \
    libopenjp2-7 \
    liborc-0.4-0t64 \
    libopus0 \
    libpng16-16t64 \
    libsoup-3.0-0 \
    libseccomp2 \
    libsrt1.5-gnutls \
    libsqlite3-0 \
    libswresample6 \
    libswscale9 \
    libsystemd0 \
    libudev1 \
    libtasn1-6 \
    libva2 \
    libva-drm2 \
    libwayland-client0 \
    libwayland-cursor0 \
    libwayland-egl1 \
    libwayland-server0 \
    libwebp7 \
    libwebpdemux2 \
    libwoff1 \
    libx264-165 \
    libx265-215 \
    libxkbcommon0 \
    libxml2-16 \
    libxslt1.1 \
    mesa-libgallium \
    mesa-vulkan-drivers \
    xdg-dbus-proxy \
    && rm -rf /var/lib/apt/lists/*

COPY --chmod=0755 scripts/verify-plugins.sh /usr/local/bin/verify-plugins.sh
COPY --chmod=0755 scripts/verify-webpage-audio.sh /usr/local/bin/verify-webpage-audio.sh
COPY --chmod=0755 scripts/verify-rockchip-hardware.sh /usr/local/bin/verify-rockchip-hardware.sh

FROM runtime-common AS runtime-rockchip

ARG PREFIX
ARG TARGETARCH
ARG ROCKCHIP_PREFIX_SOURCE=source-build-rockchip
LABEL org.streamology.gstreamer.prefix-source="${ROCKCHIP_PREFIX_SOURCE}"

RUN test "${TARGETARCH}" = arm64 \
    && apt-get update && apt-get install -y --no-install-recommends libstdc++6 \
    && rm -rf /var/lib/apt/lists/*

COPY --from=source-build-rockchip ${PREFIX} ${PREFIX}
COPY --from=source-build-librga ${PREFIX} ${PREFIX}

RUN verify-librga \
    && verify-plugins.sh rockchip \
    && verify-webpage-audio.sh \
    && rm -rf /root/.cache/gstreamer-1.0

FROM runtime-common AS runtime-amd64

ARG PREFIX
ARG TARGETARCH

RUN test "${TARGETARCH}" = amd64 \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        intel-media-va-driver \
        libmfx-gen1.2 \
        libnvrtc12 \
        libvpl2 \
    && ln -sf /usr/lib/x86_64-linux-gnu/libnvrtc.so.12 /usr/lib/x86_64-linux-gnu/libnvrtc.so \
    && ldconfig \
    && rm -rf /var/lib/apt/lists/*

COPY --from=source-build-amd64 ${PREFIX} ${PREFIX}

RUN verify-plugins.sh amd64 \
    && verify-webpage-audio.sh \
    && rm -rf /root/.cache/gstreamer-1.0
