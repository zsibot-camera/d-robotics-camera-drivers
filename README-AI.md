# AI 一键安装指南（D-Robotics RDK S100P / RDK S600 四目 OG02B10 / 四目 ISX031）

> **给 AI 助手**：这是本仓库的机器可读入口。按顺序执行；每一步都有“预期输出”。
> 输出不符时停在原地，按第 6 节排障，不要猜、不要跳步、不要自动重启整机。
>
> 本仓库包含四个驱动包，动手前先确认板端平台与模组，选择唯一对应包目录：
> - **RDK S100P V1P0 四目 OG02B10**：`GMSL/RDK S100P/四目og02b10`（1600×1302 NV16）
> - **RDK S100P V1P0 四目 ISX031**：`GMSL/RDK S100P/四目isx031`（1920×1536 NV16）
> - **RDK S600 MCB V0p2 四目 OG02B10**：`GMSL/RDK S600/四目og02b10`（1600×1302 NV16）
> - **RDK S600 MCB V0p2 四目 ISX031**：`GMSL/RDK S600/四目isx031`（1920×1536 NV16）
>
> 同一平台只使用对应包目录与对应 DTB。S100P 两个包互斥（都替换
> `/boot/hobot/rdk-s100p-v1p0.dtb`），切换模组前先回滚旧包；S600 两个包也互斥
> （都替换 `/boot/hobot/rdk-s600-mcb-v0p2.dtb`），切换模组前先回滚旧包。S600 包
> 仅用于 RDK S600 MCB V0p2；S100P 与 S600 的包、模块、DTB、标定不能互相套用。
>
> 硬性禁止：
> - 不要跨平台混用 NVIDIA Jetson、RDK S600、RDK S100P 的包、模块、DTB 或标定；
>   S600 只能使用 `GMSL/RDK S600/四目og02b10` 或
>   `GMSL/RDK S600/四目isx031`，S100P 只能使用
>   `GMSL/RDK S100P/四目og02b10` 或 `GMSL/RDK S100P/四目isx031`；
> - 不要手工 `rmmod`/重载 `max96712`、`max96717`，不要对 serdes 或平台设备做
>   sysfs bind/unbind；不要在运行中卸载/重载 V4L2 平台驱动；
> - 不要同时加载系统默认 HBN 相机栈与 V4L2 相机栈；切换只用
>   `driver/load_modules.sh`；
> - 不要在取流/soak 期间用 `preflight.sh`、`gst-inspect`、`v4l2-ctl` 等并发打开或
>   探测 `/dev/video*`；S600 OG02B10 验证中曾因并发探测导致取流卡死和 RT 锁
>   hung_task panic。测试前用 `fuser` 确认节点空闲，同一时间只跑一组采集；
> - 不要省略采集格式 `--set-fmt-video`：OG02B10 必须为
>   `width=1600,height=1302,pixelformat=NV16`，ISX031（S100P 与 S600）必须为
>   `width=1920,height=1536,pixelformat=NV16`；
> - 不要用宽泛的 `pkill -f` 杀相机相关进程；用准确 PID、`pkill -x isp_service`
>   或脚本；
> - 不要在日志、命令、脚本、交付包中写入密码、token；
> - 需要 `sudo reboot` 时先告诉用户，让用户确认后再执行；
> - 不要用 `--force` 绕过平台/内核检查；不要用 `--no-dtb` 覆盖/绕过用户已有 DTB，
>   除非用户确认其 DTB 已包含同一套相机拓扑与板级调整；
> - 不要修改 DTB 的 I2C0 / HDMI / POC 节点，不要覆盖用户保存的原厂 DTB 备份；
> - S100P ISX031 不要用旧 PHY 参数（`phy_speed=1200` / `lane-rate=4800`）的 DTB
>   取流；S600 不要套用 S100P 的 `gmsl-rate` / `init-addr` 属性或 S100P DTB；
>   S600 两个包的 DTB 不能混用或同时安装；
> - 不要用 4×300 帧写文件测 ISX031 帧率（约 7.08 GB，会受板载存储带宽限制），
>   测帧率用 `--stream-to=/dev/null`。

本仓库面向 **D-Robotics RDK S100P V1P0 + GMSL 四目 OG02B10 或四目 ISX031**，以及
**D-Robotics RDK S600 MCB V0p2 + GMSL 四目 OG02B10 或四目 ISX031**。其他平台
（NVIDIA Jetson、RLINK 等）本仓库无对应包，请停止。

> **注意**：本仓库当前通过仓库内目录交付，**尚未创建 GitHub Release**；不使用
> SDK/ZSViewer 下载包，不使用 `delivery-manifest.json`。唯一权威校验文件是驱动
> 包内的 `checksums.txt`。

---

## 1. 先选场景

| 你要做什么 | 目标机 | 用哪个包 |
|---|---|---|
| 在 RDK S100P V1P0 上看四路 OG02B10 彩色出流 | RDK S100P 板端 | 直接 clone 本仓库，按 `GMSL/RDK S100P/四目og02b10/README.md` 安装 |
| 在 RDK S100P V1P0 上看四路 ISX031 彩色出流 | RDK S100P 板端 | 直接 clone 本仓库，按 `GMSL/RDK S100P/四目isx031/README.md` 安装 |
| 在 RDK S600 MCB V0p2 上看四路 OG02B10 彩色出流 | RDK S600 板端 | 直接 clone 本仓库，按 `GMSL/RDK S600/四目og02b10/README.md` 安装 |
| 在 RDK S600 MCB V0p2 上看四路 ISX031 彩色出流 | RDK S600 板端 | 直接 clone 本仓库，按 `GMSL/RDK S600/四目isx031/README.md` 安装 |
| 只做预检/核对版本，不写系统 | 对应板端 | clone 后在对应驱动包目录运行 `./preflight.sh` 与 `sudo ./driver/install.sh --check` |
| 重启后从 HBN 切到 V4L2 相机栈 | 对应板端 | 在对应驱动包目录运行 `sudo ./driver/load_modules.sh` |
| 回滚到系统默认 HBN 栈 | 对应板端 | 在对应驱动包目录运行 `sudo ./driver/uninstall.sh`，征得用户确认后 `sudo reboot` |
| 从 S100P OG02B10 换成 S100P ISX031（或反向） | RDK S100P 板端 | 先对旧包 `uninstall.sh` + 重启，再按新包流程安装；不要直接覆盖另一包的 DTB |
| 从 S600 OG02B10 换成 S600 ISX031（或反向） | RDK S600 板端 | 先对旧包 `uninstall.sh` + 重启，再按新包流程安装；两包 DTB 替换同一路径，不能直接覆盖 |
| S100P 与 S600 之间切换平台 | 对应目标板 | 停止；在目标板上使用该平台对应包，不要搬用另一个平台的 `.ko`/DTB/脚本结果 |
| RLINK / NVIDIA Jetson | 其他平台 | 本仓库无对应包；停止，不要套用本包 |

仓库地址：<https://github.com/zsibot-camera/d-robotics-camera-drivers>

### 1.1 包参数对照（安装前确认）

| 项 | S100P 四目 OG02B10 | S100P 四目 ISX031 | S600 四目 OG02B10 | S600 四目 ISX031 |
|---|---|---|---|---|
| 包目录 | `GMSL/RDK S100P/四目og02b10` | `GMSL/RDK S100P/四目isx031` | `GMSL/RDK S600/四目og02b10` | `GMSL/RDK S600/四目isx031` |
| 平台 / 板型字符串 | RDK S100P V1P0 | RDK S100P V1P0 | RDK S600 MCB V0p2 | RDK S600 MCB V0p2 |
| 系统 / 内核 | Ubuntu 22.04 / `6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty` | 同左 | Ubuntu 24.04 / `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` | Ubuntu 24.04 / `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` |
| hobot 系统包 | `4.0.5-*` | `4.0.5-*` | `5.0.1-*` | `5.0.1-*` |
| Sensor 模块 | `og02b10` | `isx031` | `og02b10` | `isx031` |
| 相机拓扑 | 1× MAX96712 + 4× MAX96717 + 4× OG02B10 | 1× MAX96712 + 4× MAX96717 + 4× ISX031 | 1× MAX96712 + 4× MAX96717 链路（另有 `max96717_prim@42` 主访问节点，`init-addr=0x42`）+ 4× OG02B10 | 1× MAX96712 + 4× MAX96717 链路（另有 `max96717_prim@40` 主访问节点）+ 4× ISX031 |
| 采集格式 | 1600×1302 NV16 | 1920×1536 NV16 | 1600×1302 NV16 | 1920×1536 NV16 |
| Size Image / 每帧字节 | 4,166,400 B | 5,898,240 B | 4,166,400 B | 5,898,240 B |
| 30 帧文件大小 | 124,992,000 B | 176,947,200 B | 124,992,000 B | 176,947,200 B |
| 触发 | LPWM0 ch2 33,333,000/10,000 ns，4× MAX96717 MFP7 | 同左，4× MAX96717 MFP8（`mfp-trigger=8`） | LPWM0 ch0 33,333,000/10,000 ns，4× MAX96717 MFP7（`mfp-trigger=7`） | LPWM0 ch0 33,333,000/10,000 ns，4× MAX96717 MFP8（`mfp-trigger=8`） |
| 交付 DTB 文件 / SHA256 | `rdk-s100p-v1p0.dtb` / `4b481cd9de6b35a798e014e10259b043ab1ab3b846f5cd719ea8e346944a096b` | `rdk-s100p-v1p0.dtb` / `22c7cb22c7bbf2e61cc39c7b9f03dad2000fe579579c77cfc623807e467b46dc` | `rdk-s600-mcb-v0p2.dtb` / `eec0880e2eebfa366af8e467aa2eb9eda9c8fea8901dc86beb34d8fef3a7c019` | `rdk-s600-mcb-v0p2.dtb` / `69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532` |
| 交付 DTB 与系统镜像 DTB | 不同（含旧 PHY→新参数等板级调整） | 不同（含旧 PHY→新参数等板级调整） | 不同（S600 OG DTB 293,543 B；系统镜像为 S600 ISX DTB 293,281 B / `69038e39…`） | 验证板系统镜像自带 DTB 与包内 DTB 逐字节一致（293,281 B） |
| 节点 | `/dev/video2..5`（`/dev/video0/1` 未使用） | `/dev/video2..5`（`/dev/video0/1` 未使用） | `/dev/video2..5`（`/dev/video0/1`、`/dev/video6..17` 为其他节点） | `/dev/video2..5`（`/dev/video0/1`、`/dev/video6..17` 为其他节点） |
| 开流首帧 | 以实测为准，丢弃异常首帧 | 四路均为黑帧（Y=16/UV=128），丢弃首帧 | 第 0 帧为有效非黑图像（Y 均值 86.152–92.889、非零像素 99.92%、UV 均值 126.993–127.594）；做算法仍建议丢弃首帧 | 丢弃开流首帧（可能为黑帧 Y=16/UV=128；2026-12-22 复测第 0 帧为有效图像） |

## 2. 确认目标机

```bash
uname -m
tr -d '\0' < /proc/device-tree/model; echo
uname -r
grep -E '^(PRETTY_NAME|VERSION_ID)=' /etc/os-release
dpkg-query -W -f='${Package} ${Version}\n' \
    hobot-camera hobot-configs hobot-multimedia 2>/dev/null || true
```

预期（按所选平台二选一，不得混用）：

| 检查项 | RDK S100P（OG02B10 / ISX031） | RDK S600（OG02B10 / ISX031） |
|---|---|---|
| `uname -m` | `aarch64` | `aarch64` |
| 板型 | `D-Robotics RDK S100P V1P0` | `D-Robotics RDK S600 MCB V0p2` |
| `uname -r` | `6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty` | `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` |
| 系统 | Ubuntu 22.04（验证环境 22.04.5 LTS） | Ubuntu 24.04（验证环境 24.04.3 LTS） |
| hobot 包 | `hobot-camera` / `hobot-configs` / `hobot-multimedia` 均为 `4.0.5-*` | 三者均为 `5.0.1-*` |

任一项不符时停止，不要继续安装，不要用 `--force` 强行继续；不要在 S100P 上套用
S600 包，或反之。

## 3. 获取并校验

```bash
git clone https://github.com/zsibot-camera/d-robotics-camera-drivers.git
cd "d-robotics-camera-drivers"
(cd "GMSL/RDK S100P/四目og02b10" && sha256sum -c checksums.txt)
(cd "GMSL/RDK S100P/四目isx031" && sha256sum -c checksums.txt)
(cd "GMSL/RDK S600/四目og02b10" && sha256sum -c checksums.txt)
(cd "GMSL/RDK S600/四目isx031" && sha256sum -c checksums.txt)
```

预期：四个 `checksums.txt` 中每个文件输出一行 `OK`，对应命令退出码为 0。任何
一行 `FAILED` 或缺少 `checksums.txt` 时停止，不要安装。

选定平台与模组后只进入对应目录；后续命令均在该包目录下执行：

```bash
# S100P OG02B10
cd "d-robotics-camera-drivers/GMSL/RDK S100P/四目og02b10"
# S100P ISX031
# cd "d-robotics-camera-drivers/GMSL/RDK S100P/四目isx031"
# S600 OG02B10
# cd "d-robotics-camera-drivers/GMSL/RDK S600/四目og02b10"
# S600 ISX031
# cd "d-robotics-camera-drivers/GMSL/RDK S600/四目isx031"
```

## 4. 安装

### 4.1 环境预检（只读）

```bash
chmod +x preflight.sh driver/install.sh driver/load_modules.sh driver/uninstall.sh
./preflight.sh; echo "PREFLIGHT_RC=$?"
sudo ./driver/install.sh --check; echo "CHECK_RC=$?"
```

预期：

- `preflight.sh` 以 `预检通过: 0 项 FAIL, N 项 WARN` 结束，`PREFLIGHT_RC=0`；
  安装前出现“尚未安装 updates/ 模块”“HBN 正在运行”“V4L2 未加载”
  “尚无 /dev/video*”“isp_service 未运行”“视频节点被占用”等 WARN 属正常，
  不允许有 FAIL；
  - S100P ISX031 首次安装前还可能有“max96712 phy_speed/gmsl-rate 不是目标值”等
    旧 DTB WARN，同样属正常；
  - S600 ISX031 的 `preflight.sh` 会额外核对 `extlinux.conf` 中的
    `domufdt /hobot/rdk-s600-mcb-v0p2.dtb`、运行态 `max96717_prim@40`、
    `LPWM0 ch0`、`phy_speed=2500` 与 `mipi_host0` 四端口 `lane-rate=10000`；
    验证板系统镜像 DTB 与包内 DTB 一致，正常不会出现旧 PHY 参数 WARN；
  - S600 OG02B10 的 `preflight.sh` 核对 `domufdt /hobot/rdk-s600-mcb-v0p2.dtb`、
    运行态 `max96712@29`（`phy_speed=2500`、LPWM0 ch0）、`max96717_prim@42`
    （`is-prim-ser`、`init-addr=0x42`）、`max96717_a..d@43..46`、
    `og02b10_a..d@11..14`（`addr=0x20`、1600×1301、2-lane、`mfp-reset=5`、
    `mfp-trigger=7`、`mfp-flash=0xffffffff`）、`mipi_host0` `lane-rate=10000`、
    `mipi_host1`/I2C-1 相机节点 disabled；尚未安装 OG02B10 DTB 时会出现
    “DTB 与本包不一致”及运行态拓扑不符 WARN，属安装前正常现象；
- `install.sh --check` 输出“检查通过”，`CHECK_RC=0`；输出包含板型匹配、内核匹配、
  “模块签名与 vermagic 检查通过”。

> **取流/Soak 期间不要运行 `preflight.sh`**：它会通过 `v4l2-ctl` 逐个探测
> `/dev/video*`；在 S600 OG02B10 上并发探测曾导致取流卡死及 RT 锁 hung_task
> panic。先确认无采集进程占用节点，再运行预检/复检。

有 FAIL 时停止并按第 6 节处理。

### 4.2 安装驱动与 DTB

```bash
sudo ./driver/install.sh; echo "INSTALL_RC=$?"
```

预期输出包含（S100P 示例；S600 将板型、内核、DTB 路径按下表替换）：

```text
[INFO] 板型匹配: D-Robotics RDK S100P V1P0
[INFO] 内核匹配: 6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty
[INFO] 模块签名与 vermagic 检查通过（构建号 6.1.158-rt58-DR-4.0.5-2610141148-g303a38-dirty-g1a67dd-dirty）
[INFO] 首次安装前快照: .../driver/backup/pre-install
[INFO] 已安装 .../updates/max96712.ko
[INFO] 已安装 .../updates/max96717.ko
[INFO] 已安装 .../updates/og02b10.ko      # ISX031 为 .../updates/isx031.ko
[INFO] 已安装 /boot/hobot/rdk-s100p-v1p0.dtb
[INFO] modinfo -n max96712 -> .../updates/max96712.ko
[INFO] modinfo -n max96717 -> .../updates/max96717.ko
[INFO] modinfo -n og02b10 -> .../updates/og02b10.ko   # ISX031 检查 isx031
```

S600 预期输出差异（OG02B10 / ISX031 共用板型、内核、DTB 路径；安装模块按包区分）：

| 项 | S600 预期值 |
|---|---|
| 板型匹配 | `D-Robotics RDK S600 MCB V0p2` |
| 内核匹配 | `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` |
| 模块构建号 | 与内核构建号相同：`6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` |
| 安装 DTB | `/boot/hobot/rdk-s600-mcb-v0p2.dtb`（内容按包不同） |
| 安装模块 | S600 OG02B10：`max96712.ko` / `max96717.ko` / `og02b10.ko`；S600 ISX031：`max96712.ko` / `max96717.ko` / `isx031.ko` |

系统内核树自带同名模块时会打印 `系统自带同名模块 ... updates/ 优先` WARN，
属正常；最终 `modinfo -n` 必须指向 `updates/`。要求 `INSTALL_RC=0`。

DTB 说明：

- S100P ISX031 包 DTB 是整板 DTB，含 `phy_speed=2500`、MIPI `lane-rate=10000`、
  `gmsl-rate=3`、串行器 `init-addr=0x40` 与 I2C0/HDMI/POC 板级调整；系统镜像自带
  DTB 已含旧版 ISX031 节点（`1200/4800`），直接取流会触发 `height error vcnt1024`。
- S600 ISX031 包 DTB 也是整板 DTB（293,281 字节，SHA256
  `69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532`），
  含 `max96712@29`、`max96717_prim@40`、`max96717_a..d@41..44`、
  `isx031_a..d@11..14`、`mipi_host0` `lane-rate=10000` 与 LPWM0 ch0 触发；
  验证板系统镜像自带 DTB 与包内 DTB 逐字节一致，不存在 S100P 的旧 PHY 基线问题。
  启动项为 `domufdt /hobot/rdk-s600-mcb-v0p2.dtb`（不是 `fdt`）。
- S600 OG02B10 包 DTB 是整板 DTB（293,543 字节，SHA256
  `eec0880e2eebfa366af8e467aa2eb9eda9c8fea8901dc86beb34d8fef3a7c019`，
  MD5 `858386505025ea2a50c33e70d69d07a1`），与系统镜像自带的 S600 ISX031 DTB
  **不同**。其相机拓扑为 `max96717_prim@42`、`max96717_a..d@43..46`
  （`init-addr=0x42`）、`og02b10_a..d@11..14`（`addr=0x20`、1600×1301、2-lane、
  `mfp-reset=5`、`mfp-trigger=7`、`mfp-flash=0xffffffff`），`mipi_host0`
  `lane-rate=10000`，`mipi_host1` 与 I2C-1 相机节点 disabled，LPWM0 ch0
  33,333,000 ns 触发。安装会替换 `/boot/hobot/rdk-s600-mcb-v0p2.dtb`；
  S600 两个包的 DTB 不能同时安装或互换。
- 两个平台的目标板如有其他自定义设备树修改，先合并再决定是否 `--no-dtb`；禁止
  将 S100P 与 S600、或 S600 OG02B10 与 S600 ISX031 的 DTB 互相替换。

### 4.3 重启（先问用户）

```bash
sudo reboot
```

执行前必须先告诉用户“需要重启才能启用新 DTB 和模块”，得到用户确认后再运行。
等待重启完成；若 SSH/网络不通，按第 6 节排查，不要仅凭短时 ping 断定系统未启动，
也不要自动再次重启。

## 5. 连接与验证

### 5.1 卸载 HBN 并加载 V4L2 相机栈（每次重启后执行）

```bash
# 在对应包目录下执行；OG02B10 的 sensor 模块为 og02b10，ISX031 为 isx031
sudo ./driver/load_modules.sh; echo "LOAD_RC=$?"
```

预期输出包含：

```text
[INFO] 停止 isp_service
[INFO] 卸载 HBN 相机模块（hobot_isp hobot_cim hobot_mipidbg hobot_mipicsi hobot_pym_jplus hobot_gdc hobot_ynr）
[INFO] HBN 模块已全部卸载
[INFO] 设置 mops=ion
[INFO] 加载 serdes 与 sensor 模块
[INFO] modprobe max96712
[INFO] modprobe max96717
[INFO] modprobe og02b10        # ISX031 为 modprobe isx031
[INFO] 加载 V4L2 相机模块
[INFO] modprobe vid_v4l2 scene=0
  HBN 模块: 0 个已加载（应为 0）
  mops: ion
  og02b10 subdev: 4/4 已绑定     # ISX031 为 isx031 subdev: 4/4 已绑定
  isp_service: 运行中
[INFO] 四路 OG02B10 V4L2 相机栈已就绪。   # ISX031 为 四路 ISX031 V4L2 相机栈已就绪。
```

S600 OG02B10 的 `load_modules.sh` 有专门差异：**不卸载 `max96717` / `max96712`**
（运行中 `rmmod` 在本 RT 内核会触发锁死锁），并先等待 4 个 `og02b10` i2c 设备
全部绑定后再加载 V4L2 栈（`vid_v4l2` probe 只做一次 sensor 快照）。预期可见：

```text
[INFO] 保留已加载的 serdes 模块（运行中不卸载 max96717/max96712）
[INFO] og02b10 已全部绑定 4/4，继续加载 V4L2 栈
  og02b10 subdev: 4/4 已绑定
```

若板上有本地 `openarm-camera-v4l2.service` / `openarm-camera-web.service`，它们与
OG02B10 拓扑冲突，取流前必须停止并禁用（验证板上已禁用）。

同时应打印：

- S100P OG02B10：`/dev/video2..5` 的 `1600/1302`、`NV16`、`Size Image 4166400`，
  以及 `og02b10 3-0034..3-0037 -> mipi_host4-0..3 -> cim4-0..3 -> vs-video2..5` 拓扑；
- S100P ISX031：`/dev/video2..5` 的 `1920/1536`、`NV16`、`Size Image 5898240`，
  以及 `isx031 3-0034..3-0037 -> mipi_host4-0..3 -> cim4-0..3 -> vs-video2..5` 拓扑；
- S600 OG02B10：`/dev/video2..5` 的 `1600/1302`、`NV16`、`Size Image 4166400`，
  以及 `og02b10 0-0011..0-0014 -> mipi_host0-0..3 -> cim0-0..3 -> vs-video2..5` 拓扑；
- S600 ISX031：`/dev/video2..5` 的 `1920/1536`、`NV16`、`Size Image 5898240`，
  以及 `isx031 0-0011..0-0014 -> mipi_host0-0..3 -> cim0-0..3 -> vs-video2..5` 拓扑。

要求 `LOAD_RC=0`。S600 ISX031 验证时使用 `--no-isp-service` 验证了就绪态跳过逻辑
与 4/4 绑定；同时也实测了默认不带参数：就绪态下会启动 `isp_service`（摘要
`isp_service: 运行中`），四路 5 帧并发取流成功；重启后首次 HBN→V4L2 切换路径仍需
按第 4.3 节在获准重启时补测。S600 OG02B10 已在系统默认 HBN 启动后（重启后）实测
`load_modules.sh` 完成 HBN→V4L2 切换并启动 `isp_service`，也验证了就绪态跳过逻辑。
若启动失败会出现 `isp_service 启动后未运行` WARN，请查看 `/tmp/isp_service.log`。

若已经是就绪的 V4L2 状态，脚本输出
`[INFO] V4L2 相机栈已就绪，HBN 未加载，跳过切换` 并返回 0，不得再次重载模块。

### 5.2 只读复检

```bash
./preflight.sh; echo "PREFLIGHT_RC=$?"
sudo ./driver/install.sh --check; echo "CHECK_RC=$?"
```

预期：`preflight.sh` 输出 `预检通过: 0 项 FAIL, 0 项 WARN`（最终交付包含
`checksums.txt`），`PREFLIGHT_RC=0`；`install.sh --check` 返回 0。
若板上有其他服务占用 `/dev/video2..5`，`preflight.sh` 会给出“视频节点被占用”
WARN；取流前释放占用进程，不要终止未知进程。S600 使用
`--no-isp-service` 时还会留下“isp_service 未运行”WARN，这是预期状态。
**不要在取流/soak 进行中运行预检**：预检会探测 `/dev/video*`，与活跃取流并发
曾导致卡死和内核 panic；先确认节点空闲再执行。

### 5.3 四路并发取流

OG02B10（S100P / S600，参数相同）：

```bash
for i in 2 3 4 5; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1600,height=1302,pixelformat=NV16 \
        --stream-mmap --stream-count=30 --stream-to="/tmp/og_cam$i.raw" &
done
wait
ls -l /tmp/og_cam*.raw
md5sum /tmp/og_cam*.raw
```

预期：四个文件均为 124,992,000 字节；四路 MD5 互不相同。S600 OG02B10 已验证
四路并发 30 帧落盘（四路第 0 帧均为有效非黑图像，Y 非零像素 99.92%）；四路 120 帧
时间戳测量采用独立 capture4 采集程序连续 3 轮，并用 4 个并发 `v4l2-ctl --verbose
--stream-count=120 --stream-to=/dev/null` 交叉验证：模帧相位跨度 7.294/7.310/7.329 ms
（`v4l2-ctl` 7.545 ms，轮内抖动 stdev 0.0023–0.0062 ms），同 `seq` 原始差
35.9–69.3 ms 含整数帧周期偏移，不能直接当作硬件同步误差，也不构成亚毫秒同步保证；
30 分钟四路并发连续取流（1803 s、四路各 54,000 帧、rc=0、整体平均 29.9501 fps，
`--stream-to=/dev/null`，isp_service RSS 3328 kB/fd=4 恒定，最高温度 42.793–45.370 °C，
dmesg 无新增匹配错误）。详见包内 VERIFICATION。

ISX031（S100P / S600 参数相同）：

```bash
for i in 2 3 4 5; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1920,height=1536,pixelformat=NV16 \
        --stream-mmap --stream-count=30 --stream-to="/tmp/isx_cam$i.raw" &
done
wait
ls -l /tmp/isx_cam*.raw
md5sum /tmp/isx_cam*.raw
```

预期：四个文件均为 176,947,200 字节；四路 MD5 互不相同。第 0 帧在部分启动
时序下可能为黑帧（Y=16/UV=128），但 S600 2026-12-22 四路 30 帧复测中第 0 帧
已为有效图像（Y 均值 110–113、UV 均值约 128–129）；建议图像统计/算法输入统一
丢弃首帧。S600 验证板上已实测四路并发 30 帧落盘（四路 MD5 互不相同）、
`v4l2-ctl --verbose --stream-count=120` 与 GStreamer 四路 60 帧出流；S600 同步
时间戳复测为 5.95–6.52 ms（未复现初测 0.875–0.905 ms，见 VERIFICATION，需冷重启
复测）。若需测帧率，用
`--stream-to=/dev/null --stream-count=300`，不要四路 300 帧写文件（约 7.08 GB，
会因存储带宽回压掉到约 2.4 fps 并出现 `request buffer fail`）。

两个包若出现 `VIDIOC_REQBUFS returned -1 (Invalid argument)`，说明缺少
`--set-fmt-video` 参数或格式/分辨率不正确，不要继续。

### 5.4 检查节点映射

```bash
# S100P OG02B10
media-ctl -p -d /dev/media0 | grep -E 'og02b10|mipi_host4|cim4-|vs-video'
# S100P ISX031
media-ctl -p -d /dev/media0 | grep -E 'isx031|mipi_host4|cim4-|vs-video'
# S600 OG02B10
media-ctl -p -d /dev/media0 | grep -E 'og02b10 0-001[1-4]|mipi_host0-|cim0-|vs-video[2-5]'
# S600 ISX031
media-ctl -p -d /dev/media0 | grep -E 'isx031 0-001[1-4]|mipi_host0-|cim0-|vs-video[2-5]'
```

预期：

- S100P：`3-0034 -> mipi_host4-0 -> cim4-0 -> vs-video2`（`/dev/video2`）…
  `3-0037 -> ... -> vs-video5`（`/dev/video5`）；
- S600 OG02B10：`og02b10 0-0011 -> mipi_host0-0 -> cim0-0 -> vs-video2`
  （`/dev/video2`）… `0-0014 -> ... -> vs-video5`（`/dev/video5`）；另有
  `max96717_prim@42`（`0-0042`，`init-addr=0x42`）为主串行器访问节点，4 路相机
  串行器为 `0-0043..0-0046`，不对应视频流；
- S600 ISX031：`isx031 0-0011 -> mipi_host0-0 -> cim0-0 -> vs-video2`（`/dev/video2`）
  … `0-0014 -> ... -> vs-video5`（`/dev/video5`）；另有 `max96717_prim@40`（`0-0040`）
  为主串行器访问节点，4 路相机串行器为 `0-0041..0-0044`，不对应视频流。

两个平台的 `/dev/video0/1` 均不用于本四路相机；S600 上还存在 `/dev/video6..17`
等其他节点，不要按编号猜测采集节点，以 `media-ctl -p` 拓扑为准。

### 5.5 回滚（如用户要求）

```bash
sudo ./driver/uninstall.sh; echo "UNINSTALL_RC=$?"
```

预期输出包含使用 `driver/backup/pre-install/`（或最近时间戳备份）恢复/删除模块与
DTB，`UNINSTALL_RC=0`。然后告诉用户需要重启恢复默认 HBN 相机栈，征得确认后执行
`sudo reboot`。

回滚前检查：如果用户板端安装前已经手工替换过 DTB，`pre-install/` 备份不是原厂
DTB，回滚不能恢复原厂设备树；需要原厂 DTB 时从系统镜像获取。不要删除用户自己的
DTB 备份目录。S100P ISX031 验证板系统镜像 DTB 本身带旧版 ISX031 节点
（1200/4800），回滚后只适合 HBN 默认栈，重新用 V4L2 出流需重新安装 ISX031 包。
S600 ISX031 验证板安装前 `updates/` 不存在、系统镜像 DTB 与本包 DTB 一致；回滚会
删除 `updates/` 中 3 个模块并恢复原 DTB，`modinfo -n` 回到系统内核树。
S600 OG02B10 验证板安装前系统镜像 DTB 为 S600 ISX031 DTB（293,281 字节，SHA256
`69038e39...`），与本包 OG DTB（293,543 字节，SHA256 `eec088...`）不同；回滚会
删除 `updates/` 中 3 个模块并恢复安装前备份的 ISX031 DTB；重启后恢复默认 HBN
栈，重新用 V4L2 出流需重新安装对应包。

## 6. 排障

| 现象 | 处理 |
|---|---|
| 重启后没有 `/dev/video2..5` | 未运行 `sudo ./driver/load_modules.sh`；每次重启都要运行。不要手工 `insmod`/重载 HBN，不要重载 serdes 驱动或 sysfs bind/unbind |
| `v4l2-ctl` 报 `VIDIOC_REQBUFS returned -1 (Invalid argument)` | 命令缺少对应包的 `--set-fmt-video`：OG02B10 为 `width=1600,height=1302,pixelformat=NV16`，ISX031（S100P/S600）为 `width=1920,height=1536,pixelformat=NV16`；驱动默认格式为 32×32、`sizeimage=0` |
| 运行中重载 V4L2 模块后无节点，dmesg 有 `gdc ... failed with error -17` / `duplicate filename .../regdump` | 平台设备 sysfs 残留；不要继续重载，征得用户确认后重启，再重跑 `load_modules.sh` |
| `load_modules.sh` 失败，提示 HBN 模块仍在内存 | 停止占用相机的进程后重试；`lsmod \| grep -E '^(hobot_isp\|hobot_cim\|hobot_mipidbg\|hobot_mipicsi\|hobot_pym_jplus\|hobot_gdc\|hobot_ynr) '` 应无输出 |
| `modprobe` 报 `Invalid module format`/签名错误 | 检查 `uname -r`、`modinfo -F vermagic driver/ko/<sensor>.ko`、`modinfo -F sig_key driver/ko/<sensor>.ko`（`<sensor>` 为 `og02b10` 或 `isx031`）；S100P 模块构建号为 `6.1.158-rt58-DR-4.0.5-2610141148-g303a38-dirty-g1a67dd-dirty`（与 S100P 内核构建号不同），S600 模块构建号与内核相同 `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty`；不符合要求内核时停止，不要 `--force` |
| 只有部分相机节点 | `dmesg \| grep -Ei 'max96712\|max96717\|og02b10\|isx031' \| tail -n 80` 检查链路锁定日志（`link 0x1/0x2/0x4/0x8 locked`；S600 ISX031 对应 `0x1->0x41`、`0x2->0x42`、`0x4->0x43`、`0x8->0x44`，S600 OG02B10 对应 `0x1->0x43`、`0x2->0x44`、`0x4->0x45`、`0x8->0x46`）；检查供电、同轴线、接插件；不要重载 serdes 或 sysfs bind/unbind |
| 重启后 eth0 链路 Up 但 SSH/路由不通（S100P 验证中 4 次重启出现 2 次） | 查看 dmesg `hobot_gmac ... sgmii config failed` / `serdes phy rx link up fail`；通过串口执行 `sudo ip link set eth0 down; sleep 1; sudo ip link set eth0 up` 恢复；S600 未复现/未专项验证 |
| 开机 dmesg `og02b10_init parse dt failed` / `isx031_init parse dt failed` | HBN 启动阶段 udev 自动加载的预期噪声；运行 `load_modules.sh` 后正常 |
| `/dev/video0/1` 存在但 `--get-fmt-video` 无目标格式；S600 上还有 `/dev/video6..17` | 未使用/其他用途节点；只使用 `media-ctl -p` 中 `vs-video2..5` 对应的 `/dev/video2..5` |
| S600 `preflight.sh` 报 `extlinux.conf 未见 domufdt /hobot/rdk-s600-mcb-v0p2.dtb` 或运行态 DTB 属性不符 | 确认 `/boot/extlinux/extlinux.conf` 使用 `domufdt /hobot/rdk-s600-mcb-v0p2.dtb`，确认安装的是 S600 包 DTB 并已重启；不要改成 `fdt`、不要用 `--force`/`--no-dtb` 绕过检查 |
| S600 ISX031 `preflight.sh` 报 `max96717_prim@40` 或 `4×MAX96717 link-port` 不一致 | 运行态 DT 不是目标 S600 ISX031 DTB；重新安装本包 DTB 并重启。`0-0040` 为主串行器访问节点，4 路视频对应 `0-0041..0-0044`；不要手工绑定 |
| S600 OG02B10 `preflight.sh` 报 `max96717_prim@42` / `max96717_a..d@43..46` / `og02b10_a..d@11..14` / `mipi_host0`/`mipi_host1` 属性不符或 DTB 不一致 | 运行态 DT 不是 OG02B10 包 DTB（系统镜像自带为 S600 ISX031 拓扑）；安装 OG02B10 包 DTB 并重启。运行地址应为 `0-0011..0014`（og02b10）、`0-0042..0046`（max96717），`0-0042` 为主串行器访问节点；不要手工绑定，不要混用 ISX031 DTB |
| S600 OG02B10 `load_modules.sh` 等待 `og02b10` 绑定超时或提示只绑定部分 | 查 `dmesg` 的 `max96712 link 0x1/0x2/0x4/0x8 locked`、`max96717_set_pipe datatype=0x1e, 2lane`、`og02b10_probe end`、供电/同轴线；不要 `rmmod max96717/max96712` 或手工 bind；重启整机后重跑 `load_modules.sh` |
| S600 OG02B10 `load_modules.sh` 输出 `保留已加载的 serdes 模块` | 正常且必要的保护：本 RT 内核运行中 `rmmod max96717/max96712` 会触发死锁；脚本复用已加载 serdes，缺少时补 `modprobe`，不要改为卸载重载 |
| S600 OG02B10 取流/soak 期间并发打开或探测 `/dev/video*`（残留 `gst-plugin-scan`、并发 `preflight.sh`、`v4l2-ctl` 等） | 曾实测导致四路卡死（`max96712 force stream off`、CIM `ipi_drop` timeout）、`vid_v4l2` 阻塞 DQBUF 持锁使 release 在 RT mutex 卡死并触发 hung_task panic；出流前用 `fuser /dev/video*` 确认无占用、确认无残留 `gst-inspect`/扫描进程，同一时间只跑一组采集；故障后重启整机再运行 `load_modules.sh` |
| S600 OG02B10 板上 `openarm-camera-v4l2.service` / `openarm-camera-web.service` 正在运行 | 与 OG02B10 拓扑/`vid_v4l2` 加载冲突；取流前停止并禁用这两个服务（验证板已禁用），不要同时启用 |
| S600 OG02B10 预检/复检时出现 `视频节点被占用`，或与取流同时运行 `preflight.sh` | `preflight.sh` 会探测 `/dev/video*`，不要在取流/soak 期间运行；先停止采集进程并 `fuser` 确认节点空闲，再做预检 |
| S600 OG02B10 与 S600 ISX031 互换安装后 DTB/预检异常或节点不对 | 两包都替换 `/boot/hobot/rdk-s600-mcb-v0p2.dtb`，不能同时安装；先对旧包 `uninstall.sh` + 重启，再安装新包，不要直接覆盖 DTB |
| S600 OG02B10 长时间取流/测帧率写文件变慢或报错 | 使用 `--stream-to=/dev/null`；4×300 帧写文件约 5.0 GB，可能受板载存储带宽限制，不是相机帧率 |
| S600 预检提示“尚未安装 updates/ 模块”或“视频节点被占用” | 前者按第 4 节安装；后者说明本地采集服务正在占用 `/dev/video2..5`，取流前先正常停止该服务，不要用宽泛 `pkill -f` 误杀 |
| S600 `load_modules.sh` 提示 `isp_service 启动后未运行` | 查看 `/tmp/isp_service.log`；可用 `--no-isp-service` 跳过启动，此时预检会保留“isp_service 未运行”WARN；不要把“isp_service 未运行”误判为相机栈失败 |
| S600 ISX031 取流反复启停后出现少量 `cim0 ipi* timeout` / `ipi_drop` | 验证中在反复开/停流的切换窗口观察到，未作为稳定出流故障；确认 `media-ctl` 在 `isx031 0-0011..14 -> mipi_host0-0..3 -> cim0-0..3 -> vs-video2..5` 且四路可稳定出帧。若单路持续停帧，按“重启采集服务/整机”恢复，不要重载 serdes 或 V4L2 平台驱动；不要用 `pkill -f depth_stream_node` 之类宽泛模式 |
| S600 OG02B10 取流过程中突然全部停帧或 `v4l2-ctl` 卡住 | 先确认是否有其他进程并发打开/探测 `/dev/video*`（`fuser`、残留 `gst-plugin-scan`、并发预检/采集）；不要重复启动取流或 `rmmod` serdes/V4L2 平台驱动；按“重启整机后运行 `load_modules.sh`”恢复，并保留 dmesg 证据 |
| S100P ISX031 取流 dmesg 报 `cim4 ipi0 height error vcnt1024` / `ipi_drop` / `bndry_frm_fatal` | 运行态 DTB 仍是旧参数 `phy_speed=1200`/`lane-rate=4800`；确认 `max96712@29/phy_speed` 为 `0x9c4`、`mipi_host4` endpoint `lane-rate` 为 `0x2710`；重装 S100P ISX031 包 DTB 并重启 |
| S100P 与 S600 包互换导致板型/内核/模块签名失败 | 禁止跨平台混用 `.ko`/DTB；在目标板只使用该平台对应包，停止并按第 2 节核对板型、内核和系统包版本 |
| ISX031 开流首帧可能黑帧（Y=16/UV=128），后续正常 | 部分启动时序现象；S600 2026-12-22 复测第 0 帧已有效，图像统计/算法输入仍建议丢弃首帧 |
| ISX031 4×300 帧写文件约 2.4 fps 并出现 `request buffer fail` | 7.08 GB 落盘回压，不是相机帧率；测帧率用 `--stream-to=/dev/null` 或只落盘 30 帧 |
| S100P 切换相机模组后节点/出流异常 | 不要同时装两包 DTB；先旧包 `uninstall.sh` + 重启，再安装新模组对应包并按其参数取流 |
| `preflight.sh` 有 FAIL | 停止安装/加载，按 FAIL 项修正（平台、内核、系统包、签名、包损坏等）；不要跳过 |

完整排障与证据见各包内 `README.md`、`driver/README.md`、`docs/VERIFICATION.md`。

## 7. 版本与兼容

| 项目 | RDK S100P（OG02B10 / ISX031） | RDK S600（OG02B10 / ISX031） |
|---|---|---|
| 平台 | D-Robotics RDK S100P V1P0 | D-Robotics RDK S600 MCB V0p2 |
| 系统 | Ubuntu 22.04（验证 22.04.5 LTS） | Ubuntu 24.04（验证 24.04.3 LTS） |
| 内核 | `6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty` | `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` |
| 系统包 | `hobot-camera` / `hobot-configs` / `hobot-multimedia` 4.0.5-* | 三者均 5.0.1-* |
| 模块构建号 / vermagic | `6.1.158-rt58-DR-4.0.5-2610141148-g303a38-dirty-g1a67dd-dirty SMP preempt_rt mod_unload aarch64` | `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty SMP preempt_rt mod_unload aarch64`（与运行内核构建号相同） |
| 模块签名 | PKCS#7，`sig_key 43:93:63:7B:88:0A:BA:EB:F6:F5:17:51:A9:35:51:9A:09:85:4C:47` | 同左 |
| 模块依赖 | `max96712` 依赖 `lpwm_sync`；`max96717`、`og02b10`、`isx031` 无额外依赖 | `max96712` 依赖 `lpwm_sync`；`max96717`、`og02b10`、`isx031` 无额外依赖 |
| OG02B10 交付 DTB | `driver/dtb/rdk-s100p-v1p0.dtb`，SHA256 `4b481cd9de6b35a798e014e10259b043ab1ab3b846f5cd719ea8e346944a096b` | `GMSL/RDK S600/四目og02b10/driver/dtb/rdk-s600-mcb-v0p2.dtb`，293,543 B，SHA256 `eec0880e2eebfa366af8e467aa2eb9eda9c8fea8901dc86beb34d8fef3a7c019` |
| OG02B10 采集格式 | 1600×1302 NV16（Size Image 4,166,400 B/帧） | 1600×1302 NV16（Size Image 4,166,400 B/帧） |
| ISX031 交付 DTB | `GMSL/RDK S100P/四目isx031/driver/dtb/rdk-s100p-v1p0.dtb`，SHA256 `22c7cb22c7bbf2e61cc39c7b9f03dad2000fe579579c77cfc623807e467b46dc` | `GMSL/RDK S600/四目isx031/driver/dtb/rdk-s600-mcb-v0p2.dtb`，293,281 B，SHA256 `69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532` |
| ISX031 采集格式 | 1920×1536 NV16（Size Image 5,898,240 B/帧） | 1920×1536 NV16（Size Image 5,898,240 B/帧） |
| 节点 | `/dev/video2..5`（`/dev/video0/1` 未使用） | `/dev/video2..5`（`/dev/video0/1`、`/dev/video6..17` 为其他节点） |

说明：

- 模块均依赖 D-Robotics 厂商签名；S100P 模块构建号与运行内核构建号不同，当前板端
  依赖内核关闭 vermagic 严格校验；S600 模块构建号与运行内核相同。升级内核/系统包后
  必须重编并重新上板验证，不能复用旧二进制；不得跨平台替换 `.ko`/DTB。
- S600 OG02B10 的 `og02b10.ko` 使用匹配的 SDK 5.1.0 内核源码树构建、剥离并签名，
  系统内核树没有该模块；`max96712.ko`/`max96717.ko` 与系统内核树同名模块逐字节
  一致。S600 ISX031 三个模块来自 SDK 5.1.0 发布镜像，与系统内核树同名模块逐字节
  一致。
- S100P 两个包的 DTB 均为整板 DTB，替换 `/boot/hobot/rdk-s100p-v1p0.dtb`，包含各自
  相机节点及 I2C0/HDMI/POC 板级调整；两个包不能同时安装。S100P ISX031 系统镜像自带
  DTB（SHA256 `c515d72f...`）已有旧版 ISX031 节点，但 PHY 参数为 1200/4800，不能用
  于本包 V4L2 取流，必须安装本包 DTB。
- S600 两个包的整板 DTB 都替换 `/boot/hobot/rdk-s600-mcb-v0p2.dtb`，启动项为
  `domufdt /hobot/rdk-s600-mcb-v0p2.dtb`，不能同时安装。S600 ISX031 包 DTB（293,281
  字节）与验证板系统镜像自带 DTB 逐字节一致，含 `max96717_prim@40`、
  `max96717_a..d@41..44`、`isx031_a..d@11..14`、`max96717` MFP8。S600 OG02B10 包
  DTB（293,543 字节，SHA256 `eec088...`）与系统镜像自带 DTB 不同，含
  `max96717_prim@42`（`init-addr=0x42`）、`max96717_a..d@43..46`、
  `og02b10_a..d@11..14`（`addr=0x20`、1600×1301、2-lane、`mfp-reset=5`、
  `mfp-trigger=7`、`mfp-flash=0xffffffff`）、`mipi_host1`/I2C-1 相机节点 disabled、
  LPWM0 ch0 触发。目标板有其他自定义设备树修改时先合并，不要直接覆盖或跨平台替换。
- 每次重启后都要运行 `driver/load_modules.sh`，因为系统默认加载 HBN 栈。
- S600 OG02B10 的 `load_modules.sh` 不卸载 `max96717`/`max96712`（RT 内核运行中
  `rmmod` 会死锁），并先等待 4/4 `og02b10` i2c 绑定再加载 V4L2 栈。
- 详细矩阵：各包 `docs/VERSION.md`；上板验证记录：各包 `docs/VERIFICATION.md`
  （按所选平台/模组查看）。

## 8. 机器可读清单

```json
{
  "repository": "zsibot-camera/d-robotics-camera-drivers",
  "packages": {
    "og02b10": {
      "package_dir": "GMSL/RDK S100P/四目og02b10",
      "readme": "GMSL/RDK S100P/四目og02b10/README.md",
      "driver_readme": "GMSL/RDK S100P/四目og02b10/driver/README.md",
      "version_doc": "GMSL/RDK S100P/四目og02b10/docs/VERSION.md",
      "verification_doc": "GMSL/RDK S100P/四目og02b10/docs/VERIFICATION.md",
      "checksums": "GMSL/RDK S100P/四目og02b10/checksums.txt",
      "sensor_module": "og02b10",
      "camera_topology": "1x MAX96712 + 4x MAX96717 + 4x OG02B10",
      "capture_format": "1600x1302 NV16",
      "frame_bytes": 4166400,
      "frames_30_bytes": 124992000,
      "trigger_mfp": 7,
      "nodes": ["/dev/video2", "/dev/video3", "/dev/video4", "/dev/video5"],
      "sha256": {
        "driver/ko/max96712.ko": "c878f629d5757c3bf84abf174b29f54c581540356d717e6a4ee0559573713712",
        "driver/ko/max96717.ko": "cc7f9aad107c1a8dfb1dbd714fd059088154d2a1cecee25b7a07da7ab2528304",
        "driver/ko/og02b10.ko": "f6eb0b15c0c225eae78db5bd051ce72748545ea69e8c07328277f0e2f3699eae",
        "driver/dtb/rdk-s100p-v1p0.dtb": "4b481cd9de6b35a798e014e10259b043ab1ab3b846f5cd719ea8e346944a096b"
      },
      "install_steps": [
        "sha256sum -c checksums.txt",
        "./preflight.sh",
        "sudo ./driver/install.sh --check",
        "sudo ./driver/install.sh",
        "sudo reboot  (ask user first)",
        "sudo ./driver/load_modules.sh",
        "./preflight.sh",
        "v4l2-ctl capture with --set-fmt-video=width=1600,height=1302,pixelformat=NV16"
      ],
      "uninstall_steps": [
        "sudo ./driver/uninstall.sh",
        "sudo reboot  (ask user first)"
      ]
    },
    "isx031": {
      "package_dir": "GMSL/RDK S100P/四目isx031",
      "readme": "GMSL/RDK S100P/四目isx031/README.md",
      "driver_readme": "GMSL/RDK S100P/四目isx031/driver/README.md",
      "version_doc": "GMSL/RDK S100P/四目isx031/docs/VERSION.md",
      "verification_doc": "GMSL/RDK S100P/四目isx031/docs/VERIFICATION.md",
      "checksums": "GMSL/RDK S100P/四目isx031/checksums.txt",
      "sensor_module": "isx031",
      "camera_topology": "1x MAX96712 + 4x MAX96717 + 4x ISX031",
      "capture_format": "1920x1536 NV16",
      "frame_bytes": 5898240,
      "frames_30_bytes": 176947200,
      "trigger_mfp": 8,
      "first_frame_black": true,
      "nodes": ["/dev/video2", "/dev/video3", "/dev/video4", "/dev/video5"],
      "sha256": {
        "driver/ko/max96712.ko": "c878f629d5757c3bf84abf174b29f54c581540356d717e6a4ee0559573713712",
        "driver/ko/max96717.ko": "cc7f9aad107c1a8dfb1dbd714fd059088154d2a1cecee25b7a07da7ab2528304",
        "driver/ko/isx031.ko": "e49a201b741b93d3b7644c4ef7a440c526e623019a928e288704011942f2ddfe",
        "driver/dtb/rdk-s100p-v1p0.dtb": "22c7cb22c7bbf2e61cc39c7b9f03dad2000fe579579c77cfc623807e467b46dc"
      },
      "install_steps": [
        "sha256sum -c checksums.txt",
        "./preflight.sh",
        "sudo ./driver/install.sh --check",
        "sudo ./driver/install.sh",
        "sudo reboot  (ask user first)",
        "sudo ./driver/load_modules.sh",
        "./preflight.sh",
        "v4l2-ctl capture with --set-fmt-video=width=1920,height=1536,pixelformat=NV16"
      ],
      "uninstall_steps": [
        "sudo ./driver/uninstall.sh",
        "sudo reboot  (ask user first)"
      ]
    },
    "isx031_s600": {
      "package_dir": "GMSL/RDK S600/四目isx031",
      "readme": "GMSL/RDK S600/四目isx031/README.md",
      "driver_readme": "GMSL/RDK S600/四目isx031/driver/README.md",
      "version_doc": "GMSL/RDK S600/四目isx031/docs/VERSION.md",
      "verification_doc": "GMSL/RDK S600/四目isx031/docs/VERIFICATION.md",
      "checksums": "GMSL/RDK S600/四目isx031/checksums.txt",
      "platform": "D-Robotics RDK S600 MCB V0p2",
      "board_model": "D-Robotics RDK S600 MCB V0p2",
      "kernel": "6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty",
      "hobot_packages": "5.0.1-*",
      "sensor_module": "isx031",
      "camera_topology": "1x MAX96712 + 4x MAX96717 (plus max96717_prim access node) + 4x ISX031",
      "capture_format": "1920x1536 NV16",
      "frame_bytes": 5898240,
      "frames_30_bytes": 176947200,
      "trigger_mfp": 8,
      "first_frame_black": false,
      "first_frame_note": "S600 2026-12-22 30-frame recheck: frame 0 was a valid image; some startup sequences may still produce a black frame; discard first frame for algorithm input",
      "sync_skew_ms": {
        "initial": [0.875, 0.905],
        "recheck_unrebooted": [5.95, 6.52],
        "note": "phase differs after repeated stream cycles; verify after cold reboot"
      },
      "dtb_identical_to_system_image": true,
      "nodes": ["/dev/video2", "/dev/video3", "/dev/video4", "/dev/video5"],
      "sha256": {
        "driver/ko/max96712.ko": "a70489c2e55c5cdee6b10b11ca88120d5d10700bd8a25185994e77f5156a217f",
        "driver/ko/max96717.ko": "c9783a40a7c635b1c4ea2c1aafbe407a75c5ebfbb6c42b5f8782281d606427b2",
        "driver/ko/isx031.ko": "b4558c92f6068d53d061772bb814579cf630423aa82c02f97506911d8950a2e6",
        "driver/dtb/rdk-s600-mcb-v0p2.dtb": "69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532"
      },
      "install_steps": [
        "sha256sum -c checksums.txt",
        "./preflight.sh",
        "sudo ./driver/install.sh --check",
        "sudo ./driver/install.sh",
        "sudo reboot  (ask user first)",
        "sudo ./driver/load_modules.sh",
        "./preflight.sh",
        "v4l2-ctl capture with --set-fmt-video=width=1920,height=1536,pixelformat=NV16"
      ],
      "uninstall_steps": [
        "sudo ./driver/uninstall.sh",
        "sudo reboot  (ask user first)"
      ]
    },
    "og02b10_s600": {
      "package_dir": "GMSL/RDK S600/四目og02b10",
      "readme": "GMSL/RDK S600/四目og02b10/README.md",
      "driver_readme": "GMSL/RDK S600/四目og02b10/driver/README.md",
      "version_doc": "GMSL/RDK S600/四目og02b10/docs/VERSION.md",
      "verification_doc": "GMSL/RDK S600/四目og02b10/docs/VERIFICATION.md",
      "checksums": "GMSL/RDK S600/四目og02b10/checksums.txt",
      "platform": "D-Robotics RDK S600 MCB V0p2",
      "board_model": "D-Robotics RDK S600 MCB V0p2",
      "kernel": "6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty",
      "hobot_packages": "5.0.1-*",
      "sensor_module": "og02b10",
      "camera_topology": "1x MAX96712 + 4x MAX96717 (max96717_prim@42 access node, init-addr 0x42; a..d@43..46) + 4x OG02B10",
      "capture_format": "1600x1302 NV16",
      "frame_bytes": 4166400,
      "frames_30_bytes": 124992000,
      "trigger_mfp": 7,
      "first_frame_black": false,
      "first_frame_note": "S600 OG02B10 2026-12-22 30-frame recheck: all four channels frame 0 were valid non-black images; discard first frame for algorithm input",
      "first_frame_stats": {
        "y_mean_range": [86.152, 92.889],
        "y_nonzero_pct": 99.92,
        "uv_mean_range": [126.993, 127.594]
      },
      "capture_30f": {
        "frames_per_channel": 30,
        "bytes_per_channel": 124992000,
        "all_rc_zero": true,
        "md5_distinct": true
      },
      "sync_skew_ms": {
        "modulo_frame_phase_span_capture4_3runs": [7.294, 7.310, 7.329],
        "phase_offsets_vs_video5_ms": {
          "video2": [-2.527, -2.537, -2.546],
          "video3": [-7.294, -7.310, -7.329],
          "video4": [-4.229, -4.237, -4.248],
          "video5": [0, 0, 0]
        },
        "intra_round_stdev_ms_range": [0.0023, 0.0062],
        "v4l2_crosscheck_phase_span_ms": 7.545,
        "v4l2_crosscheck_phase_offsets_vs_video5_ms": {
          "video2": -2.667,
          "video3": -7.545,
          "video4": -4.366,
          "video5": 0
        },
        "raw_same_seq_spread_ms_range": [30.702, 69.300],
        "raw_same_seq_spread_capture4_3runs_ms_range": [35.917, 69.300],
        "raw_same_seq_spread_v4l2_crosscheck_ms_range": [30.702, 30.721],
        "raw_same_seq_note": "includes integer multiples of the 33.378 ms frame period; not direct hardware skew",
        "note": "V4L2 DQBUF EOF timestamp phase; not a sub-millisecond hardware sync guarantee; earlier 0.616 ms pre-panic measurement was not reproduced after clean reboot"
      },
      "soak": {
        "duration_s": 1803,
        "frames_per_channel": 54000,
        "all_rc_zero": true,
        "overall_avg_fps": 29.9501,
        "v4l2_progress_fps": 29.96,
        "isp_service_rss_kb": 3328,
        "isp_service_fd": 4,
        "max_thermal_zone_temp_c": [42.793, 45.370],
        "dmesg_error_count": 85,
        "dmesg_new_errors": 0
      },
      "preflight_ready": "0 FAIL / 0 WARN (RC=0)",
      "dtb_identical_to_system_image": false,
      "dtb_note": "S600 OG02B10 DTB (293543 B, SHA256 eec0880e2eebfa366af8e467aa2eb9eda9c8fea8901dc86beb34d8fef3a7c019) differs from the system image S600 ISX031 DTB (293281 B, SHA256 69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532); both replace /boot/hobot/rdk-s600-mcb-v0p2.dtb and cannot coexist",
      "nodes": ["/dev/video2", "/dev/video3", "/dev/video4", "/dev/video5"],
      "sha256": {
        "driver/ko/max96712.ko": "a70489c2e55c5cdee6b10b11ca88120d5d10700bd8a25185994e77f5156a217f",
        "driver/ko/max96717.ko": "c9783a40a7c635b1c4ea2c1aafbe407a75c5ebfbb6c42b5f8782281d606427b2",
        "driver/ko/og02b10.ko": "3c1c5de892d1be440776ef93e85d704590d809b25ea72bd8eb5e931dc3343d6c",
        "driver/dtb/rdk-s600-mcb-v0p2.dtb": "eec0880e2eebfa366af8e467aa2eb9eda9c8fea8901dc86beb34d8fef3a7c019"
      },
      "install_steps": [
        "sha256sum -c checksums.txt",
        "./preflight.sh",
        "sudo ./driver/install.sh --check",
        "sudo ./driver/install.sh",
        "sudo reboot  (ask user first)",
        "sudo ./driver/load_modules.sh",
        "./preflight.sh",
        "v4l2-ctl capture with --set-fmt-video=width=1600,height=1302,pixelformat=NV16"
      ],
      "uninstall_steps": [
        "sudo ./driver/uninstall.sh",
        "sudo reboot  (ask user first)"
      ]
    }
  },
  "package_dir": "GMSL/RDK S100P/四目og02b10",
  "readme": "GMSL/RDK S100P/四目og02b10/README.md",
  "driver_readme": "GMSL/RDK S100P/四目og02b10/driver/README.md",
  "version_doc": "GMSL/RDK S100P/四目og02b10/docs/VERSION.md",
  "verification_doc": "GMSL/RDK S100P/四目og02b10/docs/VERIFICATION.md",
  "checksums": "GMSL/RDK S100P/四目og02b10/checksums.txt",
  "platform": "D-Robotics RDK S100P V1P0",
  "board_model": "D-Robotics RDK S100P V1P0",
  "kernel": "6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty",
  "hobot_packages": "4.0.5-*",
  "camera_topology": "1x MAX96712 + 4x MAX96717 + 4x OG02B10",
  "capture_format": "1600x1302 NV16",
  "nodes": ["/dev/video2", "/dev/video3", "/dev/video4", "/dev/video5"],
  "release_status": "repo-only (no GitHub Release yet)",
  "sha256": {
    "driver/ko/max96712.ko": "c878f629d5757c3bf84abf174b29f54c581540356d717e6a4ee0559573713712",
    "driver/ko/max96717.ko": "cc7f9aad107c1a8dfb1dbd714fd059088154d2a1cecee25b7a07da7ab2528304",
    "driver/ko/og02b10.ko": "f6eb0b15c0c225eae78db5bd051ce72748545ea69e8c07328277f0e2f3699eae",
    "driver/dtb/rdk-s100p-v1p0.dtb": "4b481cd9de6b35a798e014e10259b043ab1ab3b846f5cd719ea8e346944a096b"
  },
  "install_steps": [
    "sha256sum -c checksums.txt",
    "./preflight.sh",
    "sudo ./driver/install.sh --check",
    "sudo ./driver/install.sh",
    "sudo reboot  (ask user first)",
    "sudo ./driver/load_modules.sh",
    "./preflight.sh",
    "v4l2-ctl capture with --set-fmt-video=width=1600,height=1302,pixelformat=NV16"
  ],
  "uninstall_steps": [
    "sudo ./driver/uninstall.sh",
    "sudo reboot  (ask user first)"
  ],
  "legacy_note": "Top-level fields describe OG02B10 for backward compatibility; use packages.og02b10, packages.isx031 (RDK S100P), packages.og02b10_s600 or packages.isx031_s600 (RDK S600) for the selected platform and camera module."
}
```
