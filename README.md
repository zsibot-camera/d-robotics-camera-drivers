# D-Robotics 相机驱动、SDK 与工具

智身科技（GENISOM AI）视觉传感器团队面向 D-Robotics RDK S600 / S100P 平台的
相机驱动、SDK 与上位机工具发布仓库。

> 客户侧 AI 助手：直接阅读 [README-AI.md](README-AI.md)，按里面的命令校验并安装
> RDK S100P 四目 OG02B10 驱动包。人类用户按下面的“交付包下载 / 快速开始”操作即可。

## 支持内容

- **相机驱动**：RDK S600 / S100P 的 MIPI CSI 相机模组驱动
  （RDK S100P 四目 OG02B10 驱动包已提供，见下方）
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
- RDK S100P 四目 OG02B10 驱动包：仓库内目录交付，见下方“交付包下载”；AI 入口为
  根目录 [README-AI.md](README-AI.md)。

## 交付包下载

> 本仓库目前通过仓库内目录交付，暂未创建 GitHub Release。克隆仓库后使用各驱动
> 目录内的 `checksums.txt` 校验；发布 Release 后会在此补充下载链接与 `SHA256SUMS`。

| 交付物 | 位置 | 适用 |
| --- | --- | --- |
| RDK S100P 四目 OG02B10 驱动 | [四目 OG02B10 驱动包](GMSL/RDK%20S100P/四目og02b10/) | D-Robotics RDK S100P V1P0 四路彩色出流（V4L2 相机栈，卸载默认 HBN 栈） |

下载/克隆后先校验：

```bash
cd "GMSL/RDK S100P/四目og02b10"
sha256sum -c checksums.txt
```

## 内容

| 平台 | 接口 | 相机模组 | 说明 |
| --- | --- | --- | --- |
| D-Robotics RDK S100P V1P0 | GMSL | 四目 OG02B10 | [四路彩色驱动包](GMSL/RDK%20S100P/四目og02b10/)（3 个内核模块 + 整板 DTB + HBN→V4L2 切换脚本） |
| D-Robotics RDK S600 | — | — | 暂未发布 |
| RLINK | — | — | 暂未发布 |

## 交付形式

以二进制交付为主：内核驱动（`.ko`）、整板设备树（`.dtb`）、安装/加载/回滚脚本、
预检脚本、文档与 `checksums.txt`，不包含源码、内部头文件、测试、构建脚本、SDK、
ROS2 节点、深度算法或标定文件。

RDK S100P 四目 OG02B10 采用 V4L2 相机栈出流（四路 1600×1302 NV16）；系统默认启动
HBN 相机栈，安装重启后需运行 `driver/load_modules.sh` 停止 `isp_service`、卸载
HBN 模块并加载 V4L2 模块。**每次重启后都需要运行一次。**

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

## 常见问题

| 现象 | 处理 |
|---|---|
| 重启后没有 `/dev/video2..5` | 没有运行 `sudo ./driver/load_modules.sh`；每次重启后都要执行 |
| `v4l2-ctl` 报 `VIDIOC_REQBUFS -1 (Invalid argument)` | 缺少 `--set-fmt-video=width=1600,height=1302,pixelformat=NV16` |
| 运行中重载 V4L2 模块后无节点，dmesg 报 `gdc ... error -17` | 平台设备 sysfs 残留；`sudo reboot` 后重跑 `load_modules.sh`，不要运行中重载 |
| 模块无法加载/签名错误 | 检查 `uname -r`、`modinfo -F vermagic/sig_key`；不要 `--force` 硬装；换内核需重编 |
| 只有部分相机节点 | 查 dmesg `link 0x1/0x2/0x4/0x8 locked`、供电/线束；不要手工重载 serdes 或 sysfs bind/unbind |
| 重启后 eth0 链路 Up 但无数据 | 板级偶发 SGMII 启动竞争；串口执行 `sudo ip link set eth0 down; sleep 1; sudo ip link set eth0 up` |
| 开机日志 `og02b10_init parse dt failed` | HBN 启动阶段 udev 自动加载的预期噪声；运行 `load_modules.sh` 后正常 |
| `/dev/video0/1` 无有效格式 | 未使用的 `cim0`/`cim1` 节点，使用 `/dev/video2..5` |

每个驱动目录的 `README.md` 和 `driver/README.md` 提供更完整的排障说明与验证证据。

## 相关仓库

- [nvidia-jetson-camera-drivers](https://github.com/zsibot-camera/nvidia-jetson-camera-drivers) — NVIDIA Jetson 平台
- [ZSCamera_sdk](https://github.com/zsibot-camera/ZSCamera_sdk) — 统一相机与双目深度 SDK
- [ZSViewer-delivery](https://github.com/zsibot-camera/ZSViewer-delivery) — 上位机工具交付仓库
- [.github](https://github.com/zsibot-camera/.github) — 组织展示页
