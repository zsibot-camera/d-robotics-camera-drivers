# D-Robotics 相机驱动、SDK 与工具

智身科技（GENISOM AI）视觉传感器团队面向 D-Robotics RDK S600 / S100P 平台的
相机驱动、SDK 与上位机工具发布仓库。

> 客户侧 AI 助手：直接阅读 [README-AI.md](README-AI.md)，按里面的命令校验并安装
> RDK S100P 四目 OG02B10 / 四目 ISX031 或 RDK S600 四目 ISX031 驱动包。人类用户按下面的“交付包下载 / 快速开始”操作即可。

## 支持内容

- **相机驱动**：RDK S600 / S100P 的 MIPI CSI 相机模组驱动
  （RDK S100P 四目 OG02B10、RDK S100P 四目 ISX031、RDK S600 四目 ISX031 驱动包已提供，见下方）
- **统一 SDK**：[ZSCamera_sdk](https://github.com/zsibot-camera/ZSCamera_sdk) —
  C++17 相机与双目深度 SDK，覆盖 RV1126B / Orin NX / AGX Thor
- **上位机工具**：[ZSViewer](https://github.com/zsibot-camera/ZSViewer-delivery) —
  RGB-D 查看、点云、抓图、录像，支持 Linux / Windows（独立交付仓库）

> 其他驱动与交付包整理中。需要 RV1126B / RDK 现成支持时，请先通过 Issue 或商务渠道联系。

## 交付包

- 统一 SDK（C++ 头文件 + 预编译库 + 模型 + 文档）：
  [ZSCamera_sdk Releases](https://github.com/zsibot-camera/ZSCamera_sdk/releases)
- ZSViewer（Linux / Windows 安装包）：
  [ZSViewer-delivery Releases](https://github.com/zsibot-camera/ZSViewer-delivery/releases/tag/v2.1.1)
- 客户侧 AI 助手：可直接阅读上述 Release 内的 `AI-INSTALL.md`，按平台选择资产、
  校验并一键安装。
- RDK S100P 四目 OG02B10 / 四目 ISX031、RDK S600 四目 ISX031 驱动包：仓库内目录
  交付，见下方“交付包下载”；AI 入口为根目录 [README-AI.md](README-AI.md)。

## 交付包下载

> 本仓库目前通过仓库内目录交付，暂未创建 GitHub Release。克隆仓库后使用各驱动
> 目录内的 `checksums.txt` 校验；发布 Release 后会在此补充下载链接与 `SHA256SUMS`。

| 交付物 | 位置 | 适用 |
| --- | --- | --- |
| RDK S100P 四目 OG02B10 驱动 | [四目 OG02B10 驱动包](GMSL/RDK%20S100P/四目og02b10/) | D-Robotics RDK S100P V1P0 四路 OG02B10 出流（1600×1302 NV16，V4L2 相机栈，卸载默认 HBN 栈） |
| RDK S100P 四目 ISX031 驱动 | [四目 ISX031 驱动包](GMSL/RDK%20S100P/四目isx031/) | D-Robotics RDK S100P V1P0 四路 ISX031 出流（1920×1536 NV16，V4L2 相机栈，卸载默认 HBN 栈） |
| RDK S600 四目 ISX031 驱动 | [四目 ISX031 驱动包](GMSL/RDK%20S600/四目isx031/) | D-Robotics RDK S600 MCB V0p2 四路 ISX031 出流（1920×1536 NV16，V4L2 相机栈，卸载默认 HBN 栈） |

下载/克隆后先校验：

```bash
cd "GMSL/RDK S100P/四目og02b10"
sha256sum -c checksums.txt

cd "../四目isx031"
sha256sum -c checksums.txt

cd "../../RDK S600/四目isx031"
sha256sum -c checksums.txt
```

## 内容

| 平台 | 接口 | 相机模组 | 说明 |
| --- | --- | --- | --- |
| D-Robotics RDK S100P V1P0 | GMSL | 四目 OG02B10 | [四路 OG02B10 驱动包](GMSL/RDK%20S100P/四目og02b10/)（3 个内核模块 + 整板 DTB + HBN→V4L2 切换脚本，1600×1302 NV16） |
| D-Robotics RDK S100P V1P0 | GMSL | 四目 ISX031 | [四路 ISX031 驱动包](GMSL/RDK%20S100P/四目isx031/)（3 个内核模块 + 整板 DTB + HBN→V4L2 切换脚本，1920×1536 NV16） |
| D-Robotics RDK S600 MCB V0p2 | GMSL | 四目 ISX031 | [四路 ISX031 驱动包](GMSL/RDK%20S600/四目isx031/)（3 个内核模块 + 整板 DTB + HBN→V4L2 切换脚本，1920×1536 NV16） |
| RLINK | — | — | 暂未发布 |

## 交付形式

以二进制交付为主：内核驱动（`.ko`）、整板设备树（`.dtb`）、安装/加载/回滚脚本、
预检脚本、文档与 `checksums.txt`，不包含源码、内部头文件、测试、构建脚本、SDK、
ROS2 节点、深度算法或标定文件。

RDK S100P 四目 OG02B10 采用 V4L2 相机栈出流（四路 1600×1302 NV16），RDK S100P /
RDK S600 四目 ISX031 采用 V4L2 相机栈出流（四路 1920×1536 NV16）；系统默认启动
HBN 相机栈，安装重启后需运行 `driver/load_modules.sh` 停止 `isp_service`、卸载
HBN 模块并加载 V4L2 模块。**每次重启后都需要运行一次。** S100P 两个包的整板 DTB
都会替换 `/boot/hobot/rdk-s100p-v1p0.dtb`，不能同时安装，切换相机模组时先回滚旧包
再装新包；S600 包替换 `/boot/hobot/rdk-s600-mcb-v0p2.dtb`，验证板系统镜像自带
DTB 与本包 DTB 内容一致（仍保留备份/回滚流程），不能与 S100P 或其他平台包混用。

---

## 快速开始：RDK S100P GMSL 四目 OG02B10

以下流程在 D-Robotics RDK S100P V1P0 上实测通过。

### 0. 系统要求

| 项 | 版本 |
|---|---|
| 平台 | D-Robotics RDK S100P V1P0 |
| 系统 | Ubuntu 22.04（验证环境 22.04.5 LTS） |
| 内核 | `6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty` |
| 系统包 | `hobot-camera`、`hobot-configs`、`hobot-multimedia` 均为 `4.0.5-*` |
| 架构 | aarch64 |

> 本包 `.ko` 使用 D-Robotics SDK 4.0.5 源码树构建（vermagic 构建号
> `...2610141148...`），与运行内核构建号（`...2608111109...`）不同；依赖厂商
> PKCS#7 签名和 D-Robotics 内核的 vermagic 宽松策略加载。版本不匹配或升级内核
> 后必须重新构建并验证，详见 [docs/VERSION.md](GMSL/RDK%20S100P/四目og02b10/docs/VERSION.md)。

### 1. 获取代码

```bash
git clone https://github.com/zsibot-camera/d-robotics-camera-drivers.git
cd "d-robotics-camera-drivers/GMSL/RDK S100P/四目og02b10"
```

整个 `四目og02b10/` 目录可放在板端任意路径。

### 2. 环境预检

```bash
chmod +x preflight.sh driver/install.sh driver/load_modules.sh driver/uninstall.sh
sha256sum -c checksums.txt
./preflight.sh
sudo ./driver/install.sh --check
```

`preflight.sh` 和 `install.sh --check` 均为只读。安装前出现“尚未安装”“HBN 正在
运行”“尚无 /dev/video*”等 WARN 属正常，不应有 FAIL。

### 3. 安装驱动

```bash
sudo ./driver/install.sh
sudo reboot
```

安装脚本会备份已有模块/DTB 到 `driver/backup/<时间戳>/` 与
`driver/backup/pre-install/`，安装 3 个模块到
`/lib/modules/6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty/updates/`，
并替换 `/boot/hobot/rdk-s100p-v1p0.dtb`，执行 `depmod -a`。脚本不修改 extlinux，
不加载/卸载模块。

> DTB 是整板 DTB（含四目 OG02B10 节点及 RDK S100P 的 I2C0/HDMI/POC 板级调整）。
> 目标板如果有其他自定义设备树修改，请先合并后使用 `sudo ./driver/install.sh --no-dtb`。
> 首次安装前请保留原厂 DTB；若安装前板端 DTB 已被手工替换过，`pre-install/` 快照
> 不是原厂 DTB。

### 4. 重启后卸载 HBN 并加载 V4L2 相机栈

重启后执行（**每次重启后都要执行**）：

```bash
cd "d-robotics-camera-drivers/GMSL/RDK S100P/四目og02b10"
sudo ./driver/load_modules.sh
```

脚本会：

1. 停止 `isp_service`；
2. 卸载系统默认 HBN 相机模块（`hobot_isp` / `hobot_cim` / `hobot_mipidbg` /
   `hobot_mipicsi` / `hobot_pym_jplus` / `hobot_gdc` / `hobot_ynr`，最多 3 轮）；
3. 清理残留旧 V4L2 模块，卸载 `og02b10`、`max96717`、`max96712`；
4. 设置 `hobot_camsys_adapter mops=ion`；
5. 加载 `max96712` → `max96717` → `og02b10`，再加载 V4L2 相机模块并执行
   `modprobe vid_v4l2 scene=0`；
6. 等待最多 15 秒，确认 4 个 `og02b10` subdev 绑定且 4 个 1600×1302 NV16 视频节点
   就绪；
7. 启动 `isp_service`。

就绪状态下再次运行脚本会直接跳过切换，不会重载模块。

### 5. 验证四路出流

```bash
for d in /dev/video2 /dev/video3 /dev/video4 /dev/video5; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

期望每路 `1600x1302`、`NV16`、`Bytes per Line 1600`、`Size Image 4166400`。
`/dev/video0`、`/dev/video1` 是未使用的 `cim0`/`cim1` 节点，不要用于采集。

并发采集各 30 帧（必须显式带 `--set-fmt-video`）：

```bash
for i in 2 3 4 5; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1600,height=1302,pixelformat=NV16 \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.raw" &
done
wait
ls -l /tmp/cam*.raw
```

每帧 4,166,400 字节，30 帧 = 124,992,000 字节；四路内容应互不相同。缺少
`--set-fmt-video` 会导致 `VIDIOC_REQBUFS returned -1 (Invalid argument)`。

### 6. 节点映射与触发

| 链路 | 串行器运行地址 | V4L2 subdev | VC | devnode |
|---|---|---|---|---|
| A（link0） | `3-0040` | `og02b10 3-0034` | 0 | `/dev/video2` |
| B（link1） | `3-0042` | `og02b10 3-0035` | 1 | `/dev/video3` |
| C（link2） | `3-0043` | `og02b10 3-0036` | 2 | `/dev/video4` |
| D（link3） | `3-0044` | `og02b10 3-0037` | 3 | `/dev/video5` |

映射以 `media-ctl -p -d /dev/media0` 为准，不要按 `/dev/videoN` 编号假定相机字母。
MAX96712 使用 LPWM0 channel 2 产生约 30 Hz 触发（33,333,000 ns / 10,000 ns），
经 GMSL2 backchannel 下发到 4× MAX96717 MFP7。

### 7. 回滚

```bash
sudo ./driver/uninstall.sh
sudo reboot
```

优先用 `driver/backup/pre-install/` 恢复模块和 DTB；没有快照时用最近一次
`driver/backup/<时间戳>/`，都没有时删除本包安装的模块。脚本不 `rmmod`、不做
sysfs bind/unbind；重启后系统恢复默认 HBN 相机栈。

---

## 快速开始：RDK S100P GMSL 四目 ISX031

以下流程在 D-Robotics RDK S100P V1P0 上实测通过。

### 0. 系统要求

| 项 | 版本 |
|---|---|
| 平台 | D-Robotics RDK S100P V1P0 |
| 系统 | Ubuntu 22.04（验证环境 22.04.5 LTS） |
| 内核 | `6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty` |
| 系统包 | `hobot-camera`、`hobot-configs`、`hobot-multimedia` 均为 `4.0.5-*` |
| 架构 | aarch64 |

> 本包 `.ko` 与 OG02B10 包使用同一套 SDK 4.0.5 源码树构建/签名，vermagic 构建号
> `...2610141148...`，依赖 D-Robotics 厂商 PKCS#7 签名和内核的 vermagic 宽松策略
> 加载；内核或系统包变化后必须重新构建并上板验证。详见
> [docs/VERSION.md](GMSL/RDK%20S100P/四目isx031/docs/VERSION.md)。

### 1. 获取代码

```bash
git clone https://github.com/zsibot-camera/d-robotics-camera-drivers.git
cd "d-robotics-camera-drivers/GMSL/RDK S100P/四目isx031"
```

### 2. 环境预检

```bash
chmod +x preflight.sh driver/install.sh driver/load_modules.sh driver/uninstall.sh
sha256sum -c checksums.txt
./preflight.sh
sudo ./driver/install.sh --check
```

`preflight.sh` 和 `install.sh --check` 均为只读。安装前出现“尚未安装”“HBN 正在
运行”“尚无 /dev/video*”“运行态 DTB 参数为旧值”等 WARN 属正常，不应有 FAIL。

### 3. 安装驱动

```bash
sudo ./driver/install.sh
sudo reboot
```

安装脚本会备份已有模块/DTB 到 `driver/backup/<时间戳>/` 与
`driver/backup/pre-install/`，安装 `max96712.ko`、`max96717.ko`、`isx031.ko` 到
`/lib/modules/6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty/updates/`，
并替换 `/boot/hobot/rdk-s100p-v1p0.dtb`，执行 `depmod -a`。脚本不修改 extlinux，
不加载/卸载模块。

> 本包 DTB 是整板 DTB（含四目 ISX031 节点及 I2C0/HDMI/POC 板级调整），
> SHA256 `22c7cb22c7bbf2e61cc39c7b9f03dad2000fe579579c77cfc623807e467b46dc`。
> 相对系统镜像 DTB 的关键改动是 `phy_speed` 1200→2500、MIPI `lane-rate`
> 4800→10000、3 Gbps GMSL 与串行器 `init-addr=0x40`；旧参数会触发 CIM
> `height error vcnt1024`。目标板如有其他自定义设备树修改，请先合并后使用
> `sudo ./driver/install.sh --no-dtb`。系统镜像 DTB 本身也含旧版 ISX031 节点，
> 首次安装前的 `pre-install/` 快照不一定是“无相机节点”的 DTB。

### 4. 重启后卸载 HBN 并加载 V4L2 相机栈

重启后执行（**每次重启后都要执行**）：

```bash
cd "d-robotics-camera-drivers/GMSL/RDK S100P/四目isx031"
sudo ./driver/load_modules.sh
```

脚本流程与 OG02B10 包一致，差异为 sensor 模块是 `isx031`、等待 4 个 `isx031`
subdev 绑定和 4 个 1920×1536 NV16 节点就绪。就绪状态下再次运行会直接跳过切换，
不会重载模块。

### 5. 验证四路出流

```bash
for d in /dev/video2 /dev/video3 /dev/video4 /dev/video5; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

期望每路 `1920x1536`、`NV16`、`Bytes per Line 1920`、`Size Image 5898240`。
`/dev/video0`、`/dev/video1` 是未使用的 `cim0`/`cim1` 节点，不要用于采集。

并发采集各 30 帧（必须显式带 `--set-fmt-video`）：

```bash
for i in 2 3 4 5; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1920,height=1536,pixelformat=NV16 \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.raw" &
done
wait
ls -l /tmp/cam*.raw
```

每帧 5,898,240 字节，30 帧 = 176,947,200 字节；四路内容应互不相同。缺少
`--set-fmt-video` 会导致 `VIDIOC_REQBUFS returned -1 (Invalid argument)`。
开流第 0 帧四路均为黑帧（Y=16、UV=128），第 1 帧起正常，应用应丢弃首帧。
测帧率请用 `--stream-to=/dev/null`（四路并发 300 帧实测约 10.2–11.2 秒，
29.86–30.00 fps）；4×300 帧写文件约 7.08 GB，会受板载存储带宽限制掉到约 2.4 fps，
不是相机帧率。

### 6. 节点映射与触发

| 链路 | 串行器运行地址 | V4L2 subdev | VC | devnode |
|---|---|---|---|---|
| A（link0） | `3-0040` | `isx031 3-0034` | 0 | `/dev/video2` |
| B（link1） | `3-0042` | `isx031 3-0035` | 1 | `/dev/video3` |
| C（link2） | `3-0043` | `isx031 3-0036` | 2 | `/dev/video4` |
| D（link3） | `3-0044` | `isx031 3-0037` | 3 | `/dev/video5` |

映射以 `media-ctl -p -d /dev/media0` 为准。4 个 MAX96717 的 `init-addr` 均为
`0x40`，探测后运行地址为 `0x40/0x42/0x43/0x44`；ISX031 实际 I2C 地址 `0x1a`，
四颗共用。MAX96712 使用 LPWM0 channel 2 产生约 30 Hz 触发（33,333,000 ns /
10,000 ns），经 GMSL2 backchannel 下发到 4× MAX96717 MFP8（`mfp-trigger=8`）。

### 7. 回滚

```bash
sudo ./driver/uninstall.sh
sudo reboot
```

优先用 `driver/backup/pre-install/` 恢复模块和 DTB；没有快照时用最近一次
`driver/backup/<时间戳>/`，都没有时删除本包安装的 3 个模块。脚本不 `rmmod`、不做
sysfs bind/unbind；重启后系统恢复默认 HBN 相机栈。回滚到系统镜像 DTB 后该 DTB
仍带旧版 ISX031 节点（1200/4800 参数），只适合 HBN 默认栈，重新用 V4L2 出流需
重新安装本包。

---

## 快速开始：RDK S600 GMSL 四目 ISX031

以下流程在 D-Robotics RDK S600 MCB V0p2 上验证了预检、安装/回滚、就绪态 V4L2
栈加载与四路出流；首次“重启后从默认 HBN 栈切换到 V4L2 栈”请在允许重启的现场按
步骤执行并确认结果（详见 [docs/VERIFICATION.md](GMSL/RDK%20S600/四目isx031/docs/VERIFICATION.md)）。

### 0. 系统要求

| 项 | 版本 |
|---|---|
| 平台 | D-Robotics RDK S600 MCB V0p2 |
| 系统 | Ubuntu 24.04（验证环境 24.04.3 LTS） |
| 内核 | `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` |
| 系统包 | `hobot-camera`、`hobot-configs`、`hobot-multimedia` 均为 `5.0.1-*` |
| 架构 | aarch64 |

> 本包 `.ko` 来自 RDK S600 SDK 5.1.0 发布镜像，vermagic 构建号与运行内核一致，
> 并带 D-Robotics 厂商 PKCS#7 签名；内核或系统包变化后必须重新构建并验证。详见
> [docs/VERSION.md](GMSL/RDK%20S600/四目isx031/docs/VERSION.md)。

### 1. 获取代码

```bash
git clone https://github.com/zsibot-camera/d-robotics-camera-drivers.git
cd "d-robotics-camera-drivers/GMSL/RDK S600/四目isx031"
```

### 2. 环境预检

```bash
chmod +x preflight.sh driver/install.sh driver/load_modules.sh driver/uninstall.sh
sha256sum -c checksums.txt
./preflight.sh
sudo ./driver/install.sh --check
```

`preflight.sh` 和 `install.sh --check` 均为只读。安装前出现“尚未安装”“HBN 正在
运行”“尚无 /dev/video*”“`isp_service` 未运行”“视频节点被占用”等 WARN 属正常，
不应有 FAIL。S600 的启动项使用 `domufdt /hobot/rdk-s600-mcb-v0p2.dtb`，预检会
检查该字段（不是 S100P 的 `fdt`）。

### 3. 安装驱动

```bash
sudo ./driver/install.sh
sudo reboot
```

安装脚本会备份已有模块/DTB 到 `driver/backup/<时间戳>/` 与
`driver/backup/pre-install/`，安装 `max96712.ko`、`max96717.ko`、`isx031.ko` 到
`/lib/modules/6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty/updates/`，
并替换 `/boot/hobot/rdk-s600-mcb-v0p2.dtb`，执行 `depmod -a`。脚本不修改 extlinux，
不加载/卸载模块。

> 本包 DTB 是整板 DTB（SHA256
> `69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532`，
> 293,281 字节）。验证板系统镜像自带 DTB 与本包 DTB 逐字节一致，已含可用 ISX031
> 拓扑（`phy_speed=2500`、`lane-rate=10000`、LPWM0 ch0 触发，保留 `poc_en-gpios`），
> 不存在 S100P 包的旧 PHY 参数问题。目标板如有其他自定义设备树修改，请先合并后使用
> `sudo ./driver/install.sh --no-dtb`。

### 4. 重启后卸载 HBN 并加载 V4L2 相机栈

重启后执行（**每次重启后都要执行**）：

```bash
cd "d-robotics-camera-drivers/GMSL/RDK S600/四目isx031"
sudo ./driver/load_modules.sh
```

脚本流程与 S100P 包一致：停止 `isp_service`，卸载 7 个 HBN 相机模块，清理残留
V4L2 模块并逆序卸载 `isx031`/`max96717`/`max96712`，设置
`hobot_camsys_adapter mops=ion`，加载 `max96712` → `max96717` → `isx031`，再加载
V4L2 相机模块并 `modprobe vid_v4l2 scene=0`，等待 4 个 `isx031` subdev
（`0-0011..0-0014`）绑定和 4 个 1920×1536 NV16 节点就绪，最后启动 `isp_service`
（可用 `--no-isp-service` 跳过）。就绪状态下再次运行会直接跳过切换，不会重载模块。
若系统已有本地服务负责加载 V4L2 栈，脚本检测到就绪后也会跳过模块切换。

### 5. 验证四路出流

```bash
for d in /dev/video2 /dev/video3 /dev/video4 /dev/video5; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

期望每路 `1920x1536`、`NV16`、`Bytes per Line 1920`、`Size Image 5898240`。
`/dev/video0`、`/dev/video1` 以及 `/dev/video6..17` 是其他 video 节点，不是
ISX031 的 4 路采集节点；不要用于采集。

并发采集各 30 帧（必须显式带 `--set-fmt-video`）：

```bash
for i in 2 3 4 5; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1920,height=1536,pixelformat=NV16 \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.raw" &
done
wait
ls -l /tmp/cam*.raw
```

每帧 5,898,240 字节，30 帧 = 176,947,200 字节；四路内容应互不相同。缺少
`--set-fmt-video` 会导致 `VIDIOC_REQBUFS returned -1 (Invalid argument)`。
开流第 0 帧可能为黑帧（Y=16、UV=128），第 1 帧起正常，应用应丢弃首帧；
2026-12-22 S600 四路 30 帧复测中第 0 帧已为有效图像（Y 均值 110–113、
UV 均值约 128–129），仍建议应用丢弃首帧。
测帧率请用 `--stream-to=/dev/null`；4×300 帧写文件约 7.08 GB，会受板载存储带宽
限制掉帧，不是相机帧率。

### 6. 节点映射与触发

| 链路 | MAX96717 设备树节点 / 运行地址 | V4L2 subdev | VC | devnode |
|---|---|---|---|---|
| A（link0） | `max96717_a@41` / `0-0041` | `isx031 0-0011` | 0 | `/dev/video2` |
| B（link1） | `max96717_b@42` / `0-0042` | `isx031 0-0012` | 1 | `/dev/video3` |
| C（link2） | `max96717_c@43` / `0-0043` | `isx031 0-0013` | 2 | `/dev/video4` |
| D（link3） | `max96717_d@44` / `0-0044` | `isx031 0-0014` | 3 | `/dev/video5` |

设备树另有主串行器访问节点 `max96717_prim@40`（`is-prim-ser`，运行地址 `0-0040`），
不是单独的第 5 路相机。映射以 `media-ctl -p -d /dev/media0` 为准：

```text
isx031 0-0011 -> mipi_host0-0 -> cim0-0 -> vs-video2 (/dev/video2)
isx031 0-0012 -> mipi_host0-1 -> cim0-1 -> vs-video3 (/dev/video3)
isx031 0-0013 -> mipi_host0-2 -> cim0-2 -> vs-video4 (/dev/video4)
isx031 0-0014 -> mipi_host0-3 -> cim0-3 -> vs-video5 (/dev/video5)
```

- ISX031 实际 I2C 地址 `0x1a`，四颗共用，`data_type=0x1e`、4-lane。
- MAX96712 使用 LPWM0 **channel 0** 产生约 30 Hz 触发（33,333,000 ns / 10,000 ns），
  经 GMSL2 backchannel 下发到 4× MAX96717 MFP8（`mfp-trigger=8`）。
- S600 设备树没有 `gmsl-rate` / `init-addr` 属性，不要把 S100P 的 DTB 或属性直接
  套到 S600。

### 7. 回滚

```bash
sudo ./driver/uninstall.sh
sudo reboot
```

优先用 `driver/backup/pre-install/` 恢复模块和 DTB；没有快照时用最近一次
`driver/backup/<时间戳>/`，都没有时删除本包安装的 3 个模块。脚本不 `rmmod`、不做
sysfs bind/unbind；重启后系统恢复默认 HBN 相机栈。验证板系统镜像 DTB 与包内 DTB
相同，回滚后 DTB 内容不变（仍含 ISX031 拓扑），重新用 V4L2 出流需重新安装并加载
本包。

---

## 常见问题

> 下表采集格式/模块名按包区分：**OG02B10** 为 `1600x1302 NV16`（4,166,400 B/帧，
> 模块 `og02b10`）；**ISX031** 为 `1920x1536 NV16`（5,898,240 B/帧，模块 `isx031`）。
> S100P 两个包的整板 DTB 不能同时安装；S600 包只用于 RDK S600 MCB V0p2，不能与
> S100P/Jetson 包混用。

| 现象 | 处理 |
|---|---|
| 重启后没有 `/dev/video2..5` | 没有运行 `sudo ./driver/load_modules.sh`；每次重启后都要执行 |
| `v4l2-ctl` 报 `VIDIOC_REQBUFS -1 (Invalid argument)` | 缺少对应包的 `--set-fmt-video`：OG02B10 用 `width=1600,height=1302,pixelformat=NV16`，ISX031 用 `width=1920,height=1536,pixelformat=NV16` |
| 运行中重载 V4L2 模块后无节点，dmesg 报 `gdc ... error -17` | 平台设备 sysfs 残留；`sudo reboot` 后重跑 `load_modules.sh`，不要运行中重载 |
| 模块无法加载/签名错误 | 检查 `uname -r`、`modinfo -F vermagic/sig_key`；不要 `--force` 硬装；换内核需重编 |
| 只有部分相机节点 | 查 dmesg `link 0x1/0x2/0x4/0x8 locked`、供电/线束；不要手工重载 serdes 或 sysfs bind/unbind |
| 重启后 eth0 链路 Up 但无数据 | S100P 验证板偶发 SGMII 启动竞争；串口执行 `sudo ip link set eth0 down; sleep 1; sudo ip link set eth0 up`；S600 按实际网络接口排查 |
| 开机日志 `og02b10_init parse dt failed` / `isx031_init parse dt failed` | HBN 启动阶段 udev 自动加载的预期噪声；运行 `load_modules.sh` 后正常 |
| `/dev/video0/1` 无有效格式 | 未使用的 `cim0`/`cim1` 节点，使用 `/dev/video2..5`；S600 的 `/dev/video6..17` 也不是目标采集节点 |
| S100P ISX031 取流 dmesg 报 `cim4 ipi0 height error vcnt1024` / `ipi_drop` / `bndry_frm_fatal` | 运行态 DTB 仍是旧的 `phy_speed=1200` / `lane-rate=4800`；重新安装 S100P ISX031 包 DTB 并重启 |
| S600 预检提示 `domufdt` 缺失或启动项不符 | S600 使用 `domufdt /hobot/rdk-s600-mcb-v0p2.dtb`（不是 `fdt`）；核对 `/boot/extlinux/extlinux.conf` 后重启加载 |
| S600 预检提示 `isp_service` 未运行或视频节点被占用 | 若已有本地服务加载 V4L2 栈并占用节点，取流前停止占用进程；需要用 `load_modules.sh` 启动 `isp_service` 时不要加 `--no-isp-service` |
| S600 出现 `max96717_prim@40` / `0-0040` | 正常的主串行器访问节点，`is-prim-ser`；4 路相机是 `0-0041..0-0044` |
| ISX031 开流首帧可能全黑（Y=16、UV=128），后续正常 | 部分启动时序下的启动现象；S600 2026-12-22 复测第 0 帧已有效，图像统计/算法输入仍建议丢弃首帧 |
| ISX031 4×300 帧写文件只有约 2.4 fps，dmesg 报 `request buffer fail` | 7.08 GB 写盘回压，不是相机帧率；用 `--stream-to=/dev/null` 测帧率或只落盘 30 帧 |

每个驱动目录的 `README.md` 和 `driver/README.md` 提供更完整的排障说明与验证证据。

## 相关仓库

- [nvidia-jetson-camera-drivers](https://github.com/zsibot-camera/nvidia-jetson-camera-drivers) — NVIDIA Jetson 平台
- [ZSCamera_sdk](https://github.com/zsibot-camera/ZSCamera_sdk) — 统一相机与双目深度 SDK
- [ZSViewer-delivery](https://github.com/zsibot-camera/ZSViewer-delivery) — 上位机工具交付仓库
- [.github](https://github.com/zsibot-camera/.github) — 组织展示页
