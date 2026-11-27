# Intel Edison 固件归档与系统再利用仓库

本仓库用于整理 **Intel Edison** 开发板的最新社区固件、离线技术文档及 Linux 刷机工具脚本，帮助将这款经典 x86-64 开发板升级到现代 Linux 环境并重新利用。

## 当前采用的最新固件版本

- **上游项目**：[edison-fw/meta-intel-edison](https://github.com/edison-fw/meta-intel-edison)
- **发布版本**：`scarthgap`（Yocto 5.0.8 LTS，发布于 2025-04-05）
- **Linux 内核**：**v6.12.3 LTS**（x86_64 64 位架构 + 现代 ACPI）
- **引导程序**：**U-Boot v2024.10**（支持 Btrfs 与救援分区）
- **已预下载镜像**：`firmware/downloads/bookworm-433206d9.7z`（Debian 12 Bookworm 64 位完整刷机包，自带 `apt`）

## 目录结构

```text
.
├── README.md                     # 本说明文档
├── docs/
│   ├── flashing-guide.md         # 中文刷机、联网与救砖完整手册
│   ├── hardware/                 # 硬件手册编号索引与离线资料说明
│   └── edison-fw-docs/           # 离线归档的 meta-intel-edison 文档与 edison-wiki
├── docker/
│   ├── Dockerfile                # Ubuntu 24.04 (Noble) Yocto Scarthgap + Debian 构建镜像
│   ├── docker-compose.yml        # 容器挂载与特权配置（支持 btrfs loop 挂载与 debootstrap）
│   └── entrypoint.sh             # 容器启动引导提示
├── firmware/
│   ├── manifest.json             # 最新 Scarthgap 固件版本清单、URL 与 SHA256
│   └── downloads/                # 已下载的预编译固件包（.gitignore 默认忽略大文件）
└── scripts/
    ├── download-firmware.sh      # 下载、校验并解压固件（支持 Debian/Yocto/Snapshot）
    ├── docker-build-env.sh       # 一键构建并进入 Docker 固件编译环境
    ├── setup-host-udev.sh        # 配置 Linux USB DFU 与串口 udev 规则
    └── serial-console.sh         # 一键连接 Edison 115200 8N1 串口控制台
```

## 快速开始（直接刷写预编译固件）

1. **配置宿主机 USB 权限**：
   ```bash
   ./scripts/setup-host-udev.sh
   ```
2. **解压已下载的 Debian 12 固件**：
   ```bash
   ./scripts/download-firmware.sh bookworm --extract
   ```
3. **打开串口监控（另开终端）**：
   ```bash
   ./scripts/serial-console.sh
   ```
4. **使用 DFU 刷写 Btrfs 系统**：
   ```bash
   cd firmware/extracted/bookworm/toFlash
   sudo ./flashall.sh --btrfs
   ```

详细步骤、接线说明、Wi-Fi 配置及救砖方法请查阅 [`docs/flashing-guide.md`](docs/flashing-guide.md)。

## 使用 Docker 从源码自定义构建固件（可选）

如果后续需要自定义内核配置、添加驱动或从零编译 Yocto / Debian 镜像，可使用基于 **Ubuntu 24.04** 的 Docker 构建环境（避免宿主机系统版本差异，约需 50 GB 磁盘空间）：

```bash
# 1. 构建 Docker 镜像
./scripts/docker-build-env.sh build

# 2. 初始化 build-workspace（拉取 meta-intel-edison scarthgap 分支）
./scripts/docker-build-env.sh init-workspace

# 3. 进入容器构建环境
./scripts/docker-build-env.sh shell

# 4. 在容器内依次执行：
make setup        # 首次拉取 Yocto 依赖层
make image        # 编译 Yocto 镜像、内核与 U-Boot
make postbuild    # 打包 toFlash/ 目录与 Btrfs 快照
make debian       # （可选）基于编译好的内核构建 Debian 12 镜像
```
