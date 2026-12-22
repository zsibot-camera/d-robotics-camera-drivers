# RDK S600 四目 OG02B10 驱动包

D-Robotics RDK S600 MCB V0p2 上的四目 OG02B10 GMSL2 相机驱动交付包：

- 拓扑：1× MAX96712 解串器（I2C-0 `0x29`）+ 4× MAX96717 串行器
  （设备树另有主串行器访问节点 `max96717_prim@42`）+ 4× OG02B10
- 输出：四路 1600×1302 NV16（V4L2 输出格式；sensor 有效尺寸 1600×1301），
  约 30 fps，可同时出流
- 相机栈：V4L2 相机栈（`v4l2_cim` / `v4l_mipicsi` / `hobot_isp_v4l2` /
  `pym_v4l_drv` / `gdc_v4l_drv` / `hobot_ynr_v4l2` / `vid_v4l2`）；
  `load_modules.sh` 负责停止 `isp_service`、卸载系统默认 HBN 相机栈并加载 V4L2 栈
- 同步：MAX96712 由 LPWM0 channel 0 产生约 30 Hz 触发（运行期周期 33,333,000 ns、
  高电平 10,000 ns），经 GMSL2 backchannel 送到 4× MAX96717 MFP7
- 形式：**二进制驱动包**，不含源码、SDK、ROS2 节点、深度算法或标定文件

> 目录按仓库槽位命名为 `四目og02b10`。本包包含整板 DTB、3 个内核模块以及
> HBN → V4L2 相机栈切换脚本；系统默认 HBN 相机栈不会自动切到 V4L2，
> **每次重启后都需要运行一次 `driver/load_modules.sh`**。

## 1. 包内容

| 路径 | 说明 |
|---|---|
| `driver/ko/max96712.ko` | MAX96712 GMSL 解串器驱动 |
| `driver/ko/max96717.ko` | MAX96717 GMSL 串行器驱动 |
| `driver/ko/og02b10.ko` | OG02B10 sensor 驱动 |
| `driver/dtb/rdk-s600-mcb-v0p2.dtb` | RDK S600 MCB V0p2 整板设备树（含四目 OG02B10 拓扑） |
| `driver/install.sh` | 检查、备份、安装 3 个模块和 DTB，执行 `depmod` |
| `driver/load_modules.sh` | 卸载系统默认 HBN 相机栈、加载 V4L2 相机栈并确认 4 路节点 |
| `driver/uninstall.sh` | 用安装备份回滚模块和 DTB |
| `preflight.sh` | 只读预检：平台、文件、签名、依赖、安装状态、运行态 |
| `checksums.txt` | 本包文件 SHA256 |
| `docs/VERSION.md` | 版本、绑定关系、兼容与升级约束 |
| `docs/VERIFICATION.md` | 上板验证记录与证据 |

校验：

```sh
sha256sum -c checksums.txt
```

## 2. 系统要求

| 项目 | 要求 |
|---|---|
| 平台 | D-Robotics RDK S600 MCB V0p2（`/proc/device-tree/model`） |
| 架构 | aarch64 |
| 系统 | Ubuntu 24.04（验证环境 24.04.3 LTS） |
| 内核 | `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty`（`uname -r` 必须一致） |
| 系统包 | `hobot-camera`、`hobot-configs`、`hobot-multimedia` 均为 `5.0.1-*` |
| 模块签名 | 内核启用 `CONFIG_MODULE_SIG_FORCE=y`；本包 `.ko` 带 D-Robotics 厂商 PKCS#7 签名 |
| 工具 | `depmod`、`modinfo`、`modprobe`、`v4l2-ctl`、`media-ctl`、`isp_service`；建议 `fuser` |

关于内核绑定的说明（重要）：

- 本包 `max96712.ko`（40,833 B，SHA256 `a70489c2...`）和 `max96717.ko`（26,481 B，
  SHA256 `c9783a40...`）来自 D-Robotics RDK S600 SDK 5.1.0 发布镜像的
  `debian/linux-image` 目录，与验证板系统内核树
  `kernel/drivers/media/i2c/` 下同名模块逐字节一致。
- `og02b10.ko`（30,713 B，SHA256 `3c1c5de8...`）使用与验证板内核匹配的 RDK S600
  SDK 5.1.0 内核源码树构建，已执行 `--strip-debug` 去除调试段，并带 D-Robotics
  厂商 PKCS#7 签名；系统内核树中没有 `og02b10.ko`，安装后位于
  `/lib/modules/<uname -r>/updates/`。
- 三个模块 vermagic 构建号均为
  `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty`，与验证板运行内核
  `uname -r` **完全一致**；`sig_key` 为
  `43:93:63:7B:88:0A:BA:EB:F6:F5:17:51:A9:35:51:9A:09:85:4C:47`；
  `max96712.ko` 依赖 `lpwm_sync`，`max96717.ko` 与 `og02b10.ko` 无额外依赖。
- 虽然构建号一致，本包仍是**二进制交付包**，只绑定上述内核与系统包版本；
  内核、系统包或板卡配置变化后，应按目标版本 SDK 源码树重新构建、签名并重新上板
  验证，不能直接复用本包二进制。
- `driver/install.sh --force` 只跳过板型/内核版本检查，不会改变模块的 vermagic
  或签名绑定；版本不符时不要靠 `--force` 强行安装。

设备树说明（重要）：

- `driver/dtb/rdk-s600-mcb-v0p2.dtb` 是**整板 DTB**，不是 overlay。包内文件为
  293,543 字节，SHA256
  `eec0880e2eebfa366af8e467aa2eb9eda9c8fea8901dc86beb34d8fef3a7c019`，
  MD5 `858386505025ea2a50c33e70d69d07a1`。
- 验证板系统镜像自带 DTB
  `/usr/lib/linux-image-rdk-s600/hobot/rdk-s600-mcb-v0p2.dtb` 是 S600 四目 ISX031
  拓扑（293,281 字节，SHA256
  `69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532`，
  MD5 `009b1a11e48d30b5f9e4979fbb197543`），**与本包 DTB 不同**。安装本包会备份
  现有 `/boot/hobot/rdk-s600-mcb-v0p2.dtb` 并替换为 OG02B10 DTB；重启生效。
- 本包 DTB 相对系统镜像 DTB 的相机拓扑变化：`max96717_prim@42`（`init-addr=0x42`）；
  `max96717_a..d@43..46`（`init-addr=0x42`、`link-port=0..3`）；`og02b10_a..d@11..14`
  （`addr=0x20`、1600×1301、`data_type=0x1e`、`lane_num=2`、`mfp-reset=5`、
  `mfp-trigger=7`、`mfp-flash=0xffffffff`）；`mipi_host0` 四端口
  `lane-rate=10000`、`mipi_host1` 与 I2C-1 相机节点 `disabled`；
  `max96712@29` 的 `phy_speed=2500`、LPWM0 ch0 触发和
  `pwdn-gpios`/`poc_en-gpios` 保留。
- 安装脚本只备份并替换 DTB，不修改 `/boot/extlinux/extlinux.conf`。S600 启动项
  使用 `domufdt`（不是 `fdt`），预检会确认存在
  `domufdt /hobot/rdk-s600-mcb-v0p2.dtb`。
- 目标板如已有其他自定义 DTB 修改（HDMI、40-pin、其他外设或以太网），不要直接
  覆盖；需合并后使用 `sudo ./driver/install.sh --no-dtb`（仅适用于板端已包含同一套
  OG02B10 拓扑的情况）。
- S600 OG02B10 与 S600 ISX031 两个包都替换
  `/boot/hobot/rdk-s600-mcb-v0p2.dtb`，不能同时安装；切换模组前先对旧包执行
  `uninstall.sh` 并重启，再安装新包。

## 3. 快速开始

### 3.1 预检

```sh
cd 四目og02b10
./preflight.sh
./driver/install.sh --check
```

`preflight.sh` 只读；`install.sh --check` 也只检查平台、文件、签名、依赖，不写系统。
安装前出现“尚未安装”“HBN 正在运行”“尚无 /dev/video*”“DTB 与本包不一致”等
WARN 属正常，不应有 FAIL。

> **不要在取流或稳定性测试进行中运行 `preflight.sh`（或任何会打开/探测
> `/dev/video*` 的命令）。** 预检会逐节点执行 `v4l2-ctl --get-fmt-video`；
> 与活跃取流并发打开 V4L2 节点曾在本板导致四路卡死并触发内核 panic（详见
> `docs/VERIFICATION.md` 第 5 节）。先确认没有采集进程、`fuser /dev/video*` 为空，
> 再执行预检；同一时间只运行一组采集。

### 3.2 安装

```sh
sudo ./driver/install.sh
```

脚本会：

1. 校验 aarch64、板型 `D-Robotics RDK S600 MCB V0p2`、内核版本、包文件、模块
   vermagic/签名与系统依赖；
2. 将已有的 `updates/` 同名模块和 `/boot/hobot/rdk-s600-mcb-v0p2.dtb` 备份到
   `driver/backup/<时间戳>/`，首次安装另存一份 `driver/backup/pre-install/`；
3. 若系统内核树中存在同名 `max96712/max96717` 模块，打印 WARN；
   `updates/` 优先级更高，`depmod` 后使用新装版本（系统内核树中没有 `og02b10.ko`）；
4. 安装 3 个 `.ko` 到 `/lib/modules/<uname -r>/updates/`，安装 DTB 到
   `/boot/hobot/rdk-s600-mcb-v0p2.dtb`；
5. 执行 `depmod -a`，并用 `modinfo -n` 确认 3 个模块都解析到 `updates/`。

如只更新模块、不改 DTB：

```sh
sudo ./driver/install.sh --no-dtb
```

### 3.3 重启并加载相机栈

```sh
sudo reboot
```

> 需要重启整机前请先确认现场允许重启；不要通过重载 serdes 驱动代替重启。

重启后（每次重启都要执行）：

```sh
cd 四目og02b10
sudo ./driver/load_modules.sh
```

脚本行为：

1. 停止 `isp_service`；
2. 卸载系统默认 HBN 相机模块
   （`hobot_isp` / `hobot_cim` / `hobot_mipidbg` / `hobot_mipicsi` /
   `hobot_pym_jplus` / `hobot_gdc` / `hobot_ynr`，最多重试 3 轮）；
3. 仅在 HBN 切换路径清理残留的旧 V4L2 模块，并卸载 `og02b10`；
   **不卸载 `max96717` / `max96712`**：本 RT 内核运行中 `rmmod` serdes 会在
   `i2c_unregister_device()` 触发 `rtmutex deadlock`；脚本复用已加载的 serdes，
   缺少时再补 `modprobe`；
4. 设置 `hobot_camsys_adapter` 的 `mops=ion`；
5. 依次加载 `max96712` → `max96717` → `og02b10`，**先等待 4 个 `og02b10` i2c
   设备（`0-0011..0-0014`）全部绑定**，再加载 V4L2 相机模块
   （`videobuf2-*`、`v4l2-mem2mem`、`v4l_mipicsi`、`v4l2_cim`、
   `hobot_isp_v4l2`、`pym_v4l_drv`、`gdc_v4l_drv`、`hobot_ynr_v4l2`），
   最后 `modprobe vid_v4l2 scene=0`（`vid_v4l2` probe 只做一次 sensor 快照，
   必须等 4 路全部绑定后再加载）；
6. 最多等待 15 秒，确认 4 个 `og02b10` subdev（`0-0011..0-0014`）已绑定且
   4 个 1600×1302 NV16 视频节点就绪；必要时绑定 `mipi_host*` 到 `v4l-csi`；
7. 启动 `isp_service`（可用 `--no-isp-service` 跳过）。

若当前已经是就绪的 V4L2 状态且 HBN 未加载，脚本只做检查并跳过切换，不会重复
卸载/重载模块。

> **不要在运行中手工卸载/重载 V4L2 平台驱动**（如 `gdc_v4l_drv`）。平台设备
> sysfs 残留会导致后续 probe 报 `-17`（`regdump` 重名），相机实体无法初始化且没有
> `/dev/video*`，只能 `sudo reboot` 后重新运行 `load_modules.sh` 恢复。
>
> **不要在取流期间并发打开或探测 `/dev/video*`**（包括残留的 `gst-plugin-scan`、
> 并发 `preflight.sh`、并发 `v4l2-ctl`）。本板曾因此四路全部卡死并触发 hung_task
> panic，详见 `docs/VERIFICATION.md` 第 5 节。

### 3.4 验证四路出流

```sh
for d in /dev/video2 /dev/video3 /dev/video4 /dev/video5; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

期望每路：

```text
Width/Height      : 1600/1302
Pixel Format      : 'NV16' (Y/UV 4:2:2)
Bytes per Line    : 1600
Size Image        : 4166400
```

并发采集各 30 帧（**必须显式带 `--set-fmt-video`**）：

```sh
for i in 2 3 4 5; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1600,height=1302,pixelformat=NV16 \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.save" &
done
wait
ls -l /tmp/cam*.save
md5sum /tmp/cam*.save
```

每帧 1600×1302×2 = 4,166,400 字节；30 帧应为 124,992,000 字节。
四路内容应互不相同。省掉 `--set-fmt-video` 时驱动默认打开格式为 32×32、
`sizeimage=0`，`v4l2-ctl` 会报 `VIDIOC_REQBUFS returned -1 (Invalid argument)`。

注意：

- 建议应用丢弃开流首帧（本次 30 帧复测第 0 帧为有效图像，但不能依赖首帧状态
  判断出流是否正常；首帧统计见 `docs/VERIFICATION.md`）。
- **不要用长时间写文件来测帧率**：四路持续写盘会受板载存储写入带宽回压影响。
  测帧率或长时间稳定性请用 `--stream-to=/dev/null`。

## 4. 节点映射

本机实测的物理链路映射：

| 链路 | MAX96717 设备树节点 | 串行器运行地址 | V4L2 sensor subdev | VC | MIPI / CIM | devnode |
|---|---|---|---|---|---|---|
| A（link0） | `max96717_a@43`（`link-port=0`） | `0-0043` | `og02b10 0-0011` | 0 | `mipi_host0-0` / `cim0-0` | `/dev/video2` |
| B（link1） | `max96717_b@44`（`link-port=1`） | `0-0044` | `og02b10 0-0012` | 1 | `mipi_host0-1` / `cim0-1` | `/dev/video3` |
| C（link2） | `max96717_c@45`（`link-port=2`） | `0-0045` | `og02b10 0-0013` | 2 | `mipi_host0-2` / `cim0-2` | `/dev/video4` |
| D（link3） | `max96717_d@46`（`link-port=3`） | `0-0046` | `og02b10 0-0014` | 3 | `mipi_host0-3` / `cim0-3` | `/dev/video5` |

- 设备树包含 5 个 MAX96717 节点：`max96717_prim@42`（`is-prim-ser`，`init-addr=0x42`，
  主串行器访问节点，运行地址 `0-0042`）以及 4 个相机链路节点
  `max96717_a@43` / `b@44` / `c@45` / `d@46`（`init-addr=0x42`、`link-port=0..3`、
  `rx_index=0`）。
- dmesg 中 4 条 GMSL link 全部锁定：`link 0x1/0x2/0x4/0x8 locked`；对应
  `max96712 link` 映射到 `0-0043` / `0-0044` / `0-0045` / `0-0046`。
- OG02B10 的实际 I2C 地址为 `0x20`（四颗共用）；Linux V4L2 subdev 名为
  `og02b10 0-0011..0-0014`，驱动通过对应 MAX96717 链路访问，数据格式
  `data_type=0x1e`、sensor 设备树 `lane_num=2`，MAX96717 日志
  `max96717_set_pipe datatype=0x1e, 2lane, pipeZ, sensor_vc0`；
  mfp 配置 `mfp-reset=5`、`mfp-trigger=7`、`mfp-flash=0xffffffff`（驱动日志 `-1`）。
- `mipi_host0` 四个 endpoint 为 `lane-rate=10000`、`clock-lanes=0`、
  `data-lanes=1 2 3 4`、`vc_id=0..3`、`emb-en=0`；`mipi_host1` 为 `disabled`。
- 加载后 `/dev/video0`、`/dev/video1` 以及 `/dev/video6..17` 也会存在，但不是
  OG02B10 的 1600×1302 NV16 节点（未使用/其他 video 节点），不要用来采集。
- `/dev/videoN` 编号由 Linux 分配，**不等于**设备树中的 A/B/C/D 顺序。换线束、
  换接插件或改 DTB 后，以 `media-ctl -p -d /dev/media0` 为准：

```text
og02b10 0-0011 -> mipi_host0-0 -> cim0-0 -> vs-video2 (/dev/video2)
og02b10 0-0012 -> mipi_host0-1 -> cim0-1 -> vs-video3 (/dev/video3)
og02b10 0-0013 -> mipi_host0-2 -> cim0-2 -> vs-video4 (/dev/video4)
og02b10 0-0014 -> mipi_host0-3 -> cim0-3 -> vs-video5 (/dev/video5)
```

- 采集端按 **1600×1302 / NV16 / Bytes per Line 1600 / Size Image 4166400** 配置。

## 5. FSYNC 同步

```text
MAX96712 内部触发（LPWM0 channel 0，period 33,333,000 ns，duty 10,000 ns，约 30 Hz）
  └─ GMSL2 backchannel 广播到 4× MAX96717
       └─ 串行器 MFP7（GPIO_RX_GMSL）→ OG02B10 触发输入
```

- 设备树配置：`max96712@29` 下 `soc_trig_pin = 5`，
  `pwms = <&lpwm0 0 33333000 20000>`（LPWM0 channel 0，周期 33,333,000 ns），
  `trig_src = 0`，`trig_mode = 1`，`phy_speed = 2500`；OG02B10 节点
  `mfp-reset = 5`、`mfp-trigger = 7`、`mfp-flash = 0xffffffff`。
- dmesg 应出现（上板实测）：

```text
max96712 0-0029: max96712_trigger_cfg set lpwm sync period=33333000ns, duty=10000ns, calculate offset=10us
max96712 0-0029: max96712_trigger_cfg set lpwm trig_src=0, trig_mode=1
max96717 0-0043..0-0046: max96717_mfp_cfg gpio_index:7, gpio_id:1, GPIO_RX_GMSL mode
max96712 0-0029: max96712_mfp_cfg tx_mode port:0..3, gpio_index:5,gpio_id:1
max96712 0-0029: max96712_trigger_cfg period(33333000ns) and duty(10000ns) has configed
max96712 0-0029: max96712 force stream on
mipi_host0-0..3 call og02b10 0-0011..0-0014 s_stream, enable=1
```

- 四路并发采集每路 120 帧，读取 `VIDIOC_DQBUF` 时间戳并按 `seq` 对齐的测量结果见
  [docs/VERIFICATION.md](docs/VERIFICATION.md) 第 4 节：

- 3 轮四路 120 帧测量：相对 `/dev/video5` 的模帧相位为
  `video2 -2.527/-2.537/-2.546 ms`、`video3 -7.294/-7.310/-7.329 ms`、
  `video4 -4.229/-4.237/-4.248 ms`，四路模帧相位跨度为
  `7.294/7.310/7.329 ms`（3 轮漂移 ≤0.035 ms），轮内抖动标准差
  0.0023–0.0062 ms；独立 `v4l2-ctl` 交叉验证相位跨度 `7.545 ms`。
- 同 `seq` 原始最大最小差为 `35.9–69.3 ms`，包含整数帧周期（约 33.378 ms）偏移，
  不能直接当作四路硬件同步误差；`VIDIOC_DQBUF` EOF 时间戳不构成亚毫秒级硬件
  同步保证，严格同步需外部硬件验证。

## 6. 上板验证摘要（2026-12-22）

验证板：`D-Robotics RDK S600 MCB V0p2`，Ubuntu 24.04.3 LTS，内核
`6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty`。

| 项目 | 实测结果 |
|---|---|
| 节点 | `/dev/video2..5` 为 4 路 OG02B10；`/dev/video0/1`、`/dev/video6..17` 为其他节点 |
| 格式 | 四路均 1600×1302 NV16，Bytes per Line 1600，Size Image 4,166,400 B |
| GMSL link | 四路全部锁定：`link 0x1/0x2/0x4/0x8 locked, lock time is 0ms` |
| 串行器 | 运行地址 `0-0043/0-0044/0-0045/0-0046`；另有主访问节点 `0-0042` |
| 相机栈 | V4L2 栈运行，HBN 0 个，`mops=ion`，subdev 4/4 |
| 并发采集 | 四路并发各 30 帧均 rc=0、124,992,000 字节/路，MD5 互不相同（cam2 `21666f0d...`、cam3 `f0f32528...`、cam4 `731db8db...`、cam5 `5ca0a3b1...`） |
| 首帧 | 四路第 0 帧均为有效非黑图像（Y 均值 86.152–92.889、非零像素 99.92%、UV 均值 126.993–127.594），第 1 帧统计一致；做算法仍建议丢弃首帧 |
| 同步 | 3 轮 capture4 模帧相位跨度 7.294/7.310/7.329 ms（相对 video5：video2 -2.53~-2.55 ms、video3 -7.29~-7.33 ms、video4 -4.23~-4.25 ms），轮内 stdev 0.0023–0.0062 ms；独立 `v4l2-ctl` 交叉验证跨度 7.545 ms；不构成亚毫秒硬件同步保证 |
| 30 分钟稳定性 | 1803 s（板端 19:05:40–19:35:43），四路各 54,000 帧、rc=0；整体平均 29.9501 fps（v4l2 进度 29.96 fps）；isp_service PID/RSS 3328 kB/fd=4 恒定；温度 42.793–45.370 °C（均值 43.548 °C）；dmesg 匹配错误计数恒定 85（无新增） |
| 安装/回滚 | `install.sh --check`、`install.sh`、就绪态 `load_modules.sh --no-isp-service` 与默认路径（启动 `isp_service`）、`uninstall.sh` 均返回 0；回滚后模块/DTB 恢复安装前哈希，重新安装后恢复本包哈希 |
| 预检 | 最终就绪态 0 FAIL / 0 WARN（RC=0）；安装前旧 ISX031 DTB 状态 0 FAIL / 8 WARN；安装后重启未加载时 0 FAIL / 2 WARN |

完整证据与未覆盖项见 [docs/VERIFICATION.md](docs/VERIFICATION.md)。

## 7. 回滚

```sh
sudo ./driver/uninstall.sh
sudo reboot
```

脚本优先用 `driver/backup/pre-install/`（首次安装前快照）恢复；没有该快照时用
最近一次 `driver/backup/<时间戳>/`；都没有时删除 `updates/` 下本包安装的 3 个模块。
DTB 只有备份中存在时才恢复，没有备份时不会删除正在使用的启动 DTB。

注意事项：

- `uninstall.sh` 不会 `rmmod` 任何模块，也不会操作 sysfs bind/unbind；重启后系统恢复
  默认 HBN 相机栈。
- 验证板安装前 DTB 是系统镜像自带的 S600 ISX031 DTB（293,281 字节，SHA256
  `69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532`），
  与本包 OG02B10 DTB（SHA256 `eec0880e...`）不同；因此回滚会把
  `/boot/hobot/rdk-s600-mcb-v0p2.dtb` 恢复为安装前的 ISX031 DTB。HBN 默认相机栈
  可按系统默认流程启动，重新使用 OG02B10 V4L2 栈需重新安装本包并重启加载。
- 若首次安装前板端已手工替换过 DTB，`pre-install/` 保存的是当时的自定义 DTB；
  需要系统镜像 DTB 时请从系统镜像或
  `/usr/lib/linux-image-rdk-s600/hobot/rdk-s600-mcb-v0p2.dtb` 获取。

## 8. 故障排查

| 现象 | 处理 |
|---|---|
| `v4l2-ctl --stream-mmap` 报 `VIDIOC_REQBUFS returned -1 (Invalid argument)`，dmesg 有 `vid_queue_setup ... plane0 size0` / `vb2_core_reqbufs` WARN | 命令缺少 `--set-fmt-video=width=1600,height=1302,pixelformat=NV16`；驱动默认打开格式为 32×32，必须显式设置 |
| 重启后没有 `/dev/video2..5` | 未运行 `sudo ./driver/load_modules.sh`；系统默认启动 HBN 相机栈，每次重启后都要执行 |
| `load_modules.sh` 等待 `og02b10` 绑定超时或提示只绑定部分 | 查 `dmesg` 的 `max96712 link 0x1/0x2/0x4/0x8 locked`、`max96717_set_pipe datatype=0x1e, 2lane`、`og02b10_probe end`、供电/同轴线；不要 `rmmod max96717/max96712` 或手工 bind；重启整机后重跑脚本 |
| `load_modules.sh` 输出 `保留已加载的 serdes 模块` | 正常且必要的保护：本 RT 内核运行中 `rmmod max96717/max96712` 会在 `i2c_unregister_device()` 触发 `rtmutex deadlock`；脚本复用已加载 serdes，缺少时补 `modprobe`，不要改为卸载重载 |
| 取流时 dmesg 报 `cim0 ipi* ... timeout` / `ipi_drop` | 先确认 4 路是否同时被其他进程占用、是否有 `og02b10 0-0011..14` 绑定；确认 DTB 运行态参数 `phy_speed=000009c4`、`mipi_host0` endpoint `lane-rate=00002710`，并检查 `dmesg \| grep -Ei 'max96712\|max96717\|og02b10\|mipi_host'`。仅在确认属性缺失时才重装/重启，不要改驱动或降低帧率绕过 |
| `load_modules.sh` 报相机未就绪，dmesg 有 `gdc: probe ... failed with error -17` / `sysfs: cannot create duplicate filename .../regdump` | 运行中卸载/重载过 V4L2 平台驱动，sysfs 残留；`sudo reboot` 后重新运行 `load_modules.sh`，不要运行中重载 |
| 取流/soak 期间并发打开或探测 `/dev/video*`（残留 `gst-plugin-scan`、并发 `preflight.sh`、`v4l2-ctl`） | 曾实测导致四路卡死（`max96712 force stream off`、CIM `ipi_drop` timeout）、`vid_v4l2` 阻塞 DQBUF 持锁使 release 在 RT mutex 卡死并触发 hung_task panic；出流前用 `fuser /dev/video*` 确认无占用、确认无残留 `gst-inspect`/扫描进程，同一时间只跑一组采集；故障后重启整机再运行 `load_modules.sh` |
| 板上 `openarm-camera-v4l2.service` / `openarm-camera-web.service` 正在运行 | 与 OG02B10 拓扑/`vid_v4l2` 加载冲突；取流前停止并禁用这两个服务（验证板已禁用），不要同时启用 |
| 提示 HBN 模块仍在内存 | 先停止占用相机的进程，再运行 `sudo ./driver/load_modules.sh`；用 `lsmod \| grep -E 'hobot_isp\|hobot_cim\|hobot_mipidbg\|hobot_mipicsi\|hobot_pym_jplus\|hobot_gdc\|hobot_ynr'` 确认 |
| `modprobe` 报 `Invalid module format`、`Operation not permitted` 或签名错误 | 内核不是目标版本或模块签名异常；检查 `uname -r`、`modinfo -F vermagic driver/ko/og02b10.ko`、`modinfo -F sig_key driver/ko/og02b10.ko`；不要用 `--force` 硬装 |
| 只有部分 OG02B10 节点 | 看 dmesg 的 `max96712 link 0x1/0x2/0x4/0x8 locked`（对应 `0-0043..0-0046`）与 `max96717_set_pipe`、`og02b10_probe end`；检查供电、同轴线、接插件；不要手工重载 serdes 驱动 |
| 取流超时或节点被占用 | `fuser /dev/video*`；确认无其他采集进程占用；确认格式为 1600×1302 NV16；预检本身也会探测节点，不要在取流时运行 |
| 首帧图像可能全黑（Y=16、UV=128），后续帧正常 | 部分启动时序下第 0 帧可能为启动现象；本次复测第 0 帧为有效图像，做图像统计/算法时仍建议丢弃首帧 |
| `/dev/video0/1` 或 `/dev/video6..17` 没有目标格式 | 不是 OG02B10 的 4 个 1600×1302 NV16 节点；使用 `media-ctl -p` 确认 `/dev/video2..5` 映射 |
| 需要整体检查 | `./preflight.sh`（节点空闲时）；`sudo ./driver/install.sh --check`；`media-ctl -p -d /dev/media0`；`dmesg \| grep -Ei 'og02b10\|max96717\|max96712\|mipi_host\|v4l2_cim\|v4l_mipicsi' \| tail -n 80` |

**禁止** `rmmod`/重载 `max96712`、`max96717`，禁止对 serdes 设备做 sysfs
unbind/rebind；也禁止在运行中卸载/重载 V4L2 平台驱动。相机无节点时优先重启整机后
重新运行 `load_modules.sh`。

## 9. 已知风险与禁令

- **不要把 HBN 与 V4L2 两套相机栈同时使用。** 两者都占用 `mipi_host0`；只通过
  `load_modules.sh` 切换，切换后不要手工重新加载 HBN 模块。
- **不要手工 `rmmod`/重载 `max96712`/`max96717`，不要对 serdes 设备做 sysfs
  bind/unbind。** 运行中 `rmmod max96717` 在本 RT 内核会触发
  `rtmutex deadlock`（`i2c_unregister_device`），卡住进程；也不要在运行中卸载/重载
  V4L2 平台驱动（会导致 `gdc` probe `-17`，只能重启恢复）。
- **不要在取流或 soak 期间并发打开/探测 `/dev/video*`。** 曾导致四路卡死、
  `vid_v4l2` 阻塞释放路径持锁并触发 hung_task 内核 panic；任何预检/扫描/工具探测
  都要等采集进程全部退出后再执行。
- **不要跨平台混用**：本包只适用于 D-Robotics RDK S600 MCB V0p2 + 指定内核/系统包；
  不能用于 RDK S100P、NVIDIA Jetson 或其他板卡，也不要把其他平台的 `.ko`/DTB 拿来
  替换；S600 OG02B10 与 S600 ISX031 的 DTB 也不能混用。
- 安装脚本默认替换整板 DTB；目标板若有其他自定义设备树修改，请合并后使用
  `--no-dtb`，不要盲目覆盖。
- 不要在目标内核/系统包升级后继续使用本包旧二进制；模块签名和 vermagic 绑定
  需要按新版本 SDK 重编并重新验证。
- 本包不含 SDK、深度、标定、ROS2 或应用示例；不要套用其他平台/模组的标定或
  深度配置。
- 上板验证用 `.ko` 已确认无 `.debug_*` 段、无内部构建路径；不要用未剥离或带调试
  路径的构建产物替换发布包。
- 采集端必须按 V4L2 输出格式 **1600×1302 NV16** 配置；缺少 `--set-fmt-video`
  会导致 `REQBUFS` 失败。
- 采集图像时建议丢弃开流首帧（本次复测第 0 帧有效）。
- **每次重启后都要运行 `load_modules.sh`**：默认启动流程会加载 HBN 相机栈，不会
  自动加载 V4L2 栈。
- 板端若有本地 `openarm-camera-v4l2` / `openarm-camera-web` 服务，先停止并禁用；
  它们与 OG02B10 拓扑/`vid_v4l2` 加载冲突。

## 10. 验证状态

2026-12-22 在 D-Robotics RDK S600 MCB V0p2、Ubuntu 24.04.3 LTS、内核
`6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` 上完成：

- 最终交付包 `sha256sum -c checksums.txt`：`checksums.txt` 覆盖的 13 个文件全部 OK
  （包目录共 14 个文件，含 `checksums.txt` 自身）；
- 四路 `/dev/video2..5` 均为 1600×1302 NV16，每帧 4,166,400 字节；
- 四路 GMSL link 全部锁定，4 个 og02b10 subdev 绑定，`mops=ion`；
- 四路并发各 30 帧落盘：四个文件均为 124,992,000 字节，MD5 互不相同；四路第 0 帧
  均为有效非黑图像（Y 非零像素 99.92%）；
- 四路并发各 120 帧 `VIDIOC_DQBUF` 时间戳测量 3 轮：模帧相位跨度
  7.294/7.310/7.329 ms，独立 `v4l2-ctl` 交叉验证 7.545 ms（同 `seq` 原始差包含
  整数帧周期，不等同硬件同步误差；不宣称亚毫秒同步保证）；
- 30 分钟四路并发连续取流（1803 s、四路各 54,000 帧、rc=0、整体平均 29.9501 fps，
  `--stream-to=/dev/null`；isp_service RSS/fd 恒定，最高温度 42.793–45.370 °C，
  dmesg 无新增匹配错误）；
- `install.sh --check`、`install.sh`、就绪态 `load_modules.sh --no-isp-service`
  与默认路径（启动 `isp_service`）、`uninstall.sh` 均返回 0，回滚后模块/DTB 恢复
  安装前哈希，重新安装后恢复本包哈希；系统默认 HBN 启动后已实测 `load_modules.sh`
  完成 HBN→V4L2 冷切换；
- `preflight.sh` 只读预检在最终就绪态为 `0 项 FAIL, 0 项 WARN`（RC=0；安装前旧
  ISX031 DTB 状态为 0 FAIL / 8 WARN，安装后重启未加载状态为 0 FAIL / 2 WARN）；
- 验证后板端本地采集服务保持停止/禁用，未改变其他无关板端服务。

未覆盖项（详见 [docs/VERIFICATION.md](docs/VERIFICATION.md)）：多板/多模组/不同
线束的一致性、`uninstall.sh` 后重启恢复默认 HBN 栈的完整路径、多次冷重启后的同步
相位重复性、超过 30 分钟的更长时间稳定性。需要时请按应用场景补充验证。

版本与升级约束见 [docs/VERSION.md](docs/VERSION.md)，驱动细节见
[driver/README.md](driver/README.md)。
