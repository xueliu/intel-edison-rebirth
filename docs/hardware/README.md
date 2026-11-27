# Intel Edison 硬件文档与参考索引

由于 Intel 已正式停产 Edison 系列并下线了原 `software.intel.com` 下载中心，这里整理了官方硬件手册编号及本仓库已离线归档的硬件技术资料。

## 官方硬件手册编号对照

| 文档编号 | 文档名称 | 说明 |
| :--- | :--- | :--- |
| **Doc #331189** | *Intel® Edison Compute Module Hardware Guide* | 核心计算模块引脚定义、70-pin Hirose 连接器、电气与射频规范 |
| **Doc #331190** | *Intel® Edison Breakout Board Hardware Guide* | Mini Breakout 迷你扩展板原理图、供电与 I/O 引出 |
| **Doc #331191** | *Intel® Edison Kit for Arduino Hardware Guide* | Arduino 兼容扩展板布局、电平转换（TRI_STATE_ALL）、拨码开关 SW1 与外接电源说明 |
| **Doc #331192** | *Intel® Edison Native Application Guide* | 原生应用开发指南 |

> 如需上述官方 PDF 原件，可在 Internet Archive、Mouser 或 Adafruit 镜像站按编号（如 `331189` / `331190` / `331191`）检索下载并存放至本目录。

## 本仓库已离线归档的硬件资料

位于 `../edison-fw-docs/edison-wiki/`：
- `PMIC.md` — 电源管理芯片（PMIC）与供电架构
- `acpi.md` & `acpi-gpio.md` — 现代 64 位内核下的 ACPI 与 GPIO 映射
- `arduino.md` — Arduino 扩展板引脚复用与注意事项
- `assets/MCU SDK for the Intel Edison board.pdf` — Intel Edison 内置 Quark MCU 开发手册（PDF 原件）
- `images/` — 开发板正反面、恢复模式、5V 供电原理图截图
