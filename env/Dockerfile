# 《仓库夜班》交付用镜像：装好 Godot 4.8-stable、Xvfb、Mesa 软件渲染和中文字体，
# 再把整个交付包复制进 /work。在交付包根目录构建：
#   docker build -f env/Dockerfile -t night-shift .
# 构建时联网下载引擎和系统包；建好以后断网也能跑测试和启动自检。

FROM debian:bookworm-slim

ARG GODOT_VERSION=4.8-stable

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    LIBGL_ALWAYS_SOFTWARE=1 \
    GALLIUM_DRIVER=llvmpipe \
    XDG_RUNTIME_DIR=/tmp/.runtime

# 系统包：解压和下载用的工具、虚拟显示、Mesa 软件渲染库、Godot 依赖的库、中文字体。
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates curl unzip \
        xvfb xauth \
        libgl1 libglx-mesa0 libegl1 libgles2 mesa-utils \
        libfontconfig1 libfreetype6 \
        libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libxext6 \
        libasound2 libpulse0 \
        fonts-noto-cjk fonts-dejavu-core \
    && rm -rf /var/lib/apt/lists/*

# 引擎本体：官方的 Linux 版压缩包，解出可执行文件放到 PATH 里。
RUN set -eux; \
    curl -fsSL -o /tmp/godot.zip \
        "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip"; \
    unzip -q /tmp/godot.zip -d /tmp/godot; \
    install -m 755 "/tmp/godot/Godot_v${GODOT_VERSION}_linux.x86_64" /usr/local/bin/godot; \
    rm -rf /tmp/godot /tmp/godot.zip; \
    godot --version

RUN mkdir -p /tmp/.runtime && chmod 700 /tmp/.runtime

COPY . /work
WORKDIR /work

# 建完就自检一次：headless 起引擎、载入规则层，跑不动就让构建当场失败。
RUN timeout 60 godot --headless --path reference --script "$PWD/env/smoke.gd"

CMD ["bash"]
