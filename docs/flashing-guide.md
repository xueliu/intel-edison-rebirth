# Intel Edison 刷机与系统再利用指南（Linux 宿主机）

本手册基于 **`edison-fw/meta-intel-edison` Scarthgap（2025-04-05 发布）** 整理，适用于在 Linux 宿主机上将 Intel Edison 升级至现代 **64 位 Linux 6.12.3 LTS + U-Boot v2024.10 + Debian 12 (Bookworm) / Yocto 5.0.8 LTS**。

---

## 1. 准备工作

### 1.1 宿主机依赖检查
本仓库已确认宿主机需要以下工具：
- `dfu-util`（建议 0.9+，本机为 0.11）
- `7z` / `p7zip-full`（用于解压 `.7z` 镜像包）
- `screen` 或 `minicom`（串口终端）

### 1.2 配置 udev 权限规则（一次性）
执行以下命令配置 USB DFU 与串口权限，避免每次都需要 `sudo`：
```bash
./scripts/setup-host-udev.sh
```
> 若首次加入 `dialout`/`plugdev` 用户组，请重新插拔 USB 线或重新登录终端生效。

### 1.3 解压最新固件
仓库已在 `firmware/downloads/bookworm-433206d9.7z` 预下载了最新的 **Debian 12 (Bookworm) x86_64** 刷机包。
解压到 `firmware/extracted/bookworm/toFlash`：
```bash
./scripts/download-firmware.sh bookworm --extract
```
如果你想改刷更轻量的纯 **Yocto 5.0.8 LTS (Scarthgap)** 镜像：
```bash
./scripts/download-firmware.sh yocto --extract
```

---

## 2. 硬件接线与串口检查

> **重要提示**：
> 1. 刷机与启动瞬间峰值电流较大，强烈建议使用 **外接直流电源（Arduino 底板 7–15V）** 或带独立供电的 USB Hub。
> 2. **备份 `/factory` 分区**（如果旧系统仍能开机）：`/factory` 分区保存了出厂唯一的蓝牙 MAC 地址与序列号。正常刷机（甚至 `--recovery`）都不会删除它，但建议提前备份 `bluetooth_address` 与 `serial_number`。

### 2.1 接线方式
- **Arduino 扩展板**：
  1. 用两根 Micro-USB 线分别连接 **J3（串口控制台）** 与 **J16（USB OTG / DFU 数据口）**。
  2. 将板载微型拨码开关 **SW1** 拨向 **Micro-USB 一侧（Device 模式）**（靠近 Micro-USB 口，而非标准 USB-A 口）。
- **Mini Breakout 扩展板**：
  1. 用两根 Micro-USB 线分别连接 **J3（串口控制台）** 与 **J16（USB OTG / DFU 数据口）**。

### 2.2 打开串口控制台监控
另开一个终端运行：
```bash
./scripts/serial-console.sh
```
给 Edison 上电或按 **RESET** 按钮，观察串口是否输出 U-Boot 启动日志（波特率 `115200 8N1`）。

---

## 3. 刷写最新系统（DFU 模式）

进入解压后的 `toFlash` 目录：
```bash
cd firmware/extracted/bookworm/toFlash
```

### 方式 A：刷写 Btrfs 分区方案（强烈推荐）
Btrfs 方案会将旧版的 `rootfs` + `update` + `home` 合并为一块完整的 **3632 MiB Btrfs 分区**（包含 `@`、`@modules`、`@home` 子卷），并保留 64 MiB `boot` 救援分区，日后支持通过网络进行 Btrfs 快照 OTA 升级，不再依赖 USB 刷机。
```bash
sudo ./flashall.sh --btrfs
```

### 方式 B：刷写传统 ext4 分区方案
```bash
sudo ./flashall.sh
```

> 当脚本提示 **"Please plug and reboot the board"** 时，按下 Edison 扩展板上的 **RESET** 按钮（或重新插拔电源/J16 USB 线）。脚本会自动通过 `dfu-util` 刷入新版 IFWI、U-Boot v2024.10、内核及根文件系统（Btrfs 镜像较大，耗时约 3–5 分钟，请勿断电）。

---

## 4. 首次启动与联网配置

刷机完成后 Edison 会自动重启，串口终端将进入系统登录界面：
1. **验证系统信息**：
   ```bash
   uname -a          # 应看到 Linux 6.12.x x86_64
   df -h             # 检查 Btrfs / eMMC 容量
   ```
2. **Debian 用户与 SSH 配置**：
   - Debian 默认禁止 `root` 直接 SSH 登录，建议通过串口登录后创建普通用户并赋予 `sudo` 权限：
     ```bash
     adduser edison
     usermod -aG sudo edison
     ```
3. **连接 Wi-Fi（使用 `connmanctl`）**：
   ```bash
   sudo systemctl enable --now connman
   sudo connmanctl
   # 在 connmanctl 交互提示符下依次输入：
   enable wifi
   agent on
   scan wifi
   services
   connect wifi_<你的WiFi服务ID>
   # 按提示输入密码，完成后输入 quit 退出
   ```
4. **开启 USB 虚拟网卡（Gadget）**：
   ```bash
   sudo connmanctl
   enable gadget
   services
   connect gadget_<设备ID>_usb
   ```
5. **更新 Debian 软件源**：
   ```bash
   sudo apt update && sudo apt install -y aptitude htop tmux vim
   ```

---

## 5. 故障救援与救砖指南

### 5.0 已知问题：`bookworm-433206d9.7z` 启动后无法加载 Wi-Fi 等内核模块
如果刷入预编译的 `bookworm-433206d9.7z` 后串口出现：
```text
module (missing .modinfo section or name field): Only one .gnu.linkonce.this_module section must exist.
```
原因是该镜像的 `/lib/modules/$(uname -r)/` 中残留了 Yocto 生成的 `.debug/` 调试符号目录，`depmod` 误将 `.debug/*.ko` 写入了模块索引，导致 `modprobe` 加载了调试符号文件而非真正的 `.ko` 驱动。

在 Edison 串口终端执行以下两条命令清除 `.debug` 目录并重建模块索引，然后重启即可彻底修复（Wi-Fi、蓝牙、USB 等所有驱动都会恢复）：
```bash
find /lib/modules/$(uname -r) -type d -name ".debug" -exec rm -rf {} +
depmod -a
reboot
```

### 5.1 系统无法启动但 U-Boot 正常（内置救援 Shell）
上电时在串口终端狂按 `<ESC>` 中断启动进入 U-Boot 命令行，执行：
```text
run do_rescue
```
即可进入 `boot` 分区（`/dev/mmcblk0p7`）中的 `initrd` 救援系统（内置 `busybox`、`btrfs-tools`、`e2fsprogs`、`parted`）。

### 5.2 U-Boot 损坏 / 彻底变砖（`xFSTK` 底层恢复）
如果串口无任何 U-Boot 输出且 `flashall.sh` 无法检测到 DFU 设备，需使用 Edison 底层微内核模式恢复：
1. 从社区仓库编译或安装 `xFSTK`：[https://github.com/edison-fw/xFSTK](https://github.com/edison-fw/xFSTK)
2. 在 `toFlash/` 目录执行：
   ```bash
   sudo ./flashall.sh --recovery
   ```
3. 恢复 U-Boot 后，再正常执行 `sudo ./flashall.sh --btrfs` 刷入完整系统。

---

## 6. 更多离线文档索引
本仓库已在 `docs/edison-fw-docs/` 完整归档了以下原始文档：
- `docs/edison-fw-docs/meta-intel-edison/Edison/Introduction/0.6-News.md` — Scarthgap 发布说明
- `docs/edison-fw-docs/meta-intel-edison/Edison/Moving to btrfs/6.1-How-to-switch-to-btrfs.md` — Btrfs 分区与 OTA 详解
- `docs/edison-fw-docs/meta-intel-edison/Edison/Building/2.4-Recovery.md` — 灾难恢复与 xFSTK 说明
- `docs/edison-fw-docs/meta-intel-edison/Edison/Current State/4.2-networking.md` — Wi-Fi / Gadget / PPP / VPN 配置
- `docs/edison-fw-docs/edison-wiki/` — 抢救归档的原 Intel Edison Wiki（含 PMIC、ACPI、MCU SDK 等）
