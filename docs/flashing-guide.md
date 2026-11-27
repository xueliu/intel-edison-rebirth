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

## 5. 实测排错、故障救援与救砖指南

### 5.1 已知问题：`bookworm-433206d9.7z` 启动后无法加载 Wi-Fi 等内核模块
如果刷入预编译的 `bookworm-433206d9.7z` 后串口出现：
```text
module (missing .modinfo section or name field): Only one .gnu.linkonce.this_module section must exist.
```
且 `rfkill list` 为空、`modprobe -v brcmfmac` 指向 `.debug/brcmfmac.ko`：
原因是该镜像的 `/lib/modules/$(uname -r)/` 中残留了 Yocto 生成的 `.debug/` 调试符号目录，`depmod` 误将 `.debug/*.ko` 写入了模块索引，导致 `modprobe` 加载了调试符号文件而非真正的 `.ko` 驱动。

**修复方法**（清除 `.debug` 目录、重建模块索引并重启）：
```bash
find /lib/modules/$(uname -r) -type d -name ".debug" -exec rm -rf {} +
depmod -a
reboot
```

### 5.2 Wi-Fi 频繁掉线 / 卡在 `*Aa` / MAC 变为随机地址（`connman` 与 `NetworkManager` 冲突）
Debian Bookworm 镜像中 `connman.service` 与 `NetworkManager.service` 可能**同时运行**。两者会抢占 `wlan0` 和 `wpa_supplicant`（日志中可见 `Reject scan trigger since one is already pending`、`wlan0` MAC 频繁随机变化并被强制 `DOWN`、`connmanctl services` 卡在 `*Aa` 关联状态，以及 `/etc/resolv.conf` 失效导致 `Temporary failure resolving`）。

**同一台机器只能保留一个网络管理器，二选一即可**：

- **方案 A：保留 `connman`（默认，更轻量，兼容 Edison 原生 `usb0` Gadget 与按键 AP 热点脚本）**
  ```bash
  systemctl disable --now NetworkManager NetworkManager-wait-online 2>/dev/null || true
  ln -sf /run/connman/resolv.conf /etc/resolv.conf
  systemctl restart wpa_supplicant connman
  ```
- **方案 B：保留 `NetworkManager`（更习惯 `nmcli` / `nmtui`、静态 IP、VPN 等）**
  ```bash
  systemctl disable --now connman
  systemctl enable --now NetworkManager
  # 关闭扫描时随机 MAC，避免部分路由器异常
  mkdir -p /etc/NetworkManager/conf.d
  printf "[device]\nwifi.scan-rand-mac-address=no\n" > /etc/NetworkManager/conf.d/wifi-mac.conf
  systemctl restart NetworkManager
  # 一行连接 Wi-Fi（或运行 nmtui 交互配网）
  nmcli dev wifi connect "<SSID>" password "<密码>"
  ```

> **提示**：如遇大流量下载（如 `apt upgrade`）时 BCM43340 Wi-Fi 掉线，可关闭 Wi-Fi 省电并确认供电充足：
> ```bash
> iw dev wlan0 set power_save off 2>/dev/null || iwconfig wlan0 power off
> ```

### 5.3 `connmanctl` 连接 Wi-Fi 常见报错
- **报错 `Method "Connect" ... doesn't exist`**：`connect` 参数必须是 `services` 输出右侧完整的 Service ID（如 `wifi_784b87a7a98f_..._managed_psk`，支持按 `Tab` 补全），不能直接填 Wi-Fi 名称。
- **报错 `Error /net/connman/service/...: Not registered`**：在 bash 中直接执行单条 `connmanctl connect ...` 时未注册密码代理（Agent）。必须先进入交互模式开启 `agent on`：
  ```text
  connmanctl
  agent on
  connect wifi_<你的WiFi服务ID>
  ```

### 5.4 `apt update` 报错 HTTPS 证书 `not yet valid` 与 `sudo` 主机名警告
- **HTTPS 证书报 `The certificate chain uses not yet valid certificate`**：Edison 无 RTC 纽扣电池，掉电后系统时间会归零导致 TLS 校验证书失败。先校时并启用 NTP：
  ```bash
  sudo date -u -s "$(wget -qSO- --max-redirect=0 http://deb.debian.org 2>&1 | grep -i '^  Date:' | cut -d' ' -f5-8)"
  sudo timedatectl set-ntp true
  ```
  （也可直接 `sudo date -s "YYYY-MM-DD HH:MM:SS"` 手动设置，联网后建议安装 `systemd-timesyncd`。）
- **警告 `sudo: unable to resolve host edison`**：将主机名写入 `/etc/hosts`：
  ```bash
  echo "127.0.1.1 edison" | sudo tee -a /etc/hosts
  ```

### 5.5 刷机后推荐优化与常见无害日志说明

1. **Btrfs 根分区在线扩容（1.77 GiB → 3.6 GiB）**：
   预编译 Btrfs 镜像默认只占约 `1.77 GiB`，安装 `btrfs-progs` 后可在线扩容占满整个 eMMC 分区：
   ```bash
   sudo apt-get install -y btrfs-progs wireless-regdb iw
   sudo btrfs filesystem resize max /
   df -h /
   ```
2. **消除 `dpkg` 的 `lts-r0` 版本号 warning**：
   `edison-fw` 打包的内核模块版本为 `lts-r0`（不以数字开头），会导致 `apt` 每次输出大量无害 warning。可用以下命令规范化：
   ```bash
   sudo cp /var/lib/dpkg/status /var/lib/dpkg/status.bak
   sudo sed -i -e 's/^Version: lts-r0$/Version: 6.12.3-lts-r0/' -e 's/(= lts-r0)/(= 6.12.3-lts-r0)/g' /var/lib/dpkg/status
   sudo dpkg --audit
   ```
3. **消除 SSH 登录 `pam_env` 警告 & `connman` 自动联动重连**：
   ```bash
   printf "LANG=C.UTF-8\n" | sudo tee /etc/default/locale
   sudo mkdir -p /etc/systemd/system/connman.service.d
   printf "[Unit]\nPartOf=wpa_supplicant.service\nAfter=wpa_supplicant.service\n" | sudo tee /etc/systemd/system/connman.service.d/wpa-sync.conf
   sudo systemctl daemon-reload
   ```
4. **`dmesg` 中常见无害日志（无需处理）**：
   `8250_mid failed with error -16`、`fail to initialize ptp_kvm`、`Initramfs unpacking failed`、`pca953x i2c-INT3491 failed (-121)`、`sof-audio SOF firmware not found`、`brcmfmac no clm_blob/txcap_blob`、`bluetoothd Failed to init vcp/mcp/bap plugin` 均为正常硬件探测或可选组件缺失日志，不影响系统稳定性。

### 5.6 系统打底配置（SSH 公钥 / Btrfs Swap / mDNS / 基线快照）

1. **SSH 公钥免密登录与安全加固**：
   - 在宿主机将公钥推送至 Edison：
     ```bash
     ssh-copy-id -i ~/.ssh/id_rsa.pub edison@<Edison_IP>
     ```
   - 验证免密登录后，务必在 Edison 上执行 `passwd` 修改初始弱密码（以及 `sudo passwd root` 修改 `root` 密码）。确认公钥登录稳定后，可按需在 `/etc/ssh/sshd_config.d/99-hardening.conf` 中设置 `PasswordAuthentication no` 关闭密码登录。

2. **独立 Btrfs `@swap` 子卷（512 MiB Swapfile + 低 `swappiness`）**：
   - 说明：`edison-fw` 预编译的 `6.12.3-edison-acpi-preempt-rt` 内核未启用 `zram` / `zswap` 模块；同时 Btrfs 禁止对包含活动 swapfile 的子卷拍快照，因此将 swapfile 单独放在顶层 `@swap` 子卷（挂载到 `/swap`）中，既防止 1GB 内存 OOM，又不影响 `@` 根子卷随时拍快照。
   - 创建与持久化步骤：
     ```bash
     sudo mkdir -p /mnt/btrfs-top /swap
     sudo mount -o subvolid=5 /dev/mmcblk0p8 /mnt/btrfs-top
     sudo btrfs subvolume create /mnt/btrfs-top/@swap
     sudo mount -o subvol=@swap,nodatacow,noatime /dev/mmcblk0p8 /swap
     sudo btrfs filesystem mkswapfile --size 512M --uuid clear /swap/swapfile
     sudo swapon /swap/swapfile
     sudo umount /mnt/btrfs-top
     ```
   - 在 `/etc/fstab` 追加：
     ```text
     /dev/disk/by-partlabel/home /swap btrfs subvol=@swap,nodatacow,noatime 0 0
     /swap/swapfile none swap defaults,pri=10 0 0
     ```
   - 降低交换倾向保护 eMMC 寿命（`/etc/sysctl.d/99-edison-swap.conf`）：
     ```bash
     printf "vm.swappiness=10\n" | sudo tee /etc/sysctl.d/99-edison-swap.conf
     sudo sysctl -p /etc/sysctl.d/99-edison-swap.conf
     ```

3. **mDNS 局域网发现（`edison.local`）**：
   ```bash
   sudo apt-get install -y avahi-daemon libnss-mdns
   sudo systemctl enable --now avahi-daemon
   ```
   > 若 Linux 宿主机（如 Kali）执行 `ping edison.local` 提示无法解析，请确认宿主机也启用了本地 `avahi-daemon`（`sudo systemctl enable --now avahi-daemon`）。

4. **Btrfs 只读基线快照与回滚方法**：
   - **查看现有子卷与快照**：
     ```bash
     sudo btrfs subvolume list /
     ```
   - **拍摄新的只读快照**（存放在顶层 `@snapshots` 子卷下）：
     ```bash
     sudo mkdir -p /mnt/btrfs-top
     sudo mount -o subvolid=5 /dev/mmcblk0p8 /mnt/btrfs-top
     sudo btrfs subvolume create /mnt/btrfs-top/@snapshots 2>/dev/null || true
     sudo btrfs subvolume snapshot -r /mnt/btrfs-top/@ /mnt/btrfs-top/@snapshots/root-baseline-$(date +%Y%m%d)
     sudo btrfs subvolume snapshot -r /mnt/btrfs-top/@home /mnt/btrfs-top/@snapshots/home-baseline-$(date +%Y%m%d)
     sudo umount /mnt/btrfs-top
     ```
   - **从快照回滚根系统**（系统还能启动，或进入 U-Boot `run do_rescue` 救援 Shell 后均可操作）：
     ```bash
     mkdir -p /mnt/btrfs-top
     mount -o subvolid=5 /dev/mmcblk0p8 /mnt/btrfs-top
     mv /mnt/btrfs-top/@ /mnt/btrfs-top/@.broken
     btrfs subvolume snapshot /mnt/btrfs-top/@snapshots/root-baseline-20261127 /mnt/btrfs-top/@
     umount /mnt/btrfs-top
     reboot
     ```
     > 回滚重启验证正常后，再挂载 `subvolid=5` 用 `btrfs subvolume delete /mnt/btrfs-top/@.broken` 释放旧系统空间。

### 5.7 系统无法启动但 U-Boot 正常（内置救援 Shell）
上电时在串口终端狂按 `<ESC>` 中断启动进入 U-Boot 命令行，执行：
```text
run do_rescue
```
即可进入 `boot` 分区（`/dev/mmcblk0p7`）中的 `initrd` 救援系统（内置 `busybox`、`btrfs-tools`、`e2fsprogs`、`parted`）。

### 5.8 U-Boot 损坏 / 彻底变砖（`xFSTK` 底层恢复）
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
