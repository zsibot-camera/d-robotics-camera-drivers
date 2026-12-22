# RDK S600 四目 ISX031 驱动包

D-Robotics RDK S600 MCB V0p2 上的四目 ISX031 GMSL2 相机驱动交付包：

- 拓扑：1× MAX96712 解串器（I2C-0 `0x29`）+ 4× MAX96717 串行器
  （设备树另有主串行器访问节点 `max96717_prim@40`）+ 4× ISX031
- 输出：四路 1920×1536 NV16（V4L2 输出格式），约 30 fps，可同时出流
- 相机栈：V4L2 相机栈（`v4l2_cim` / `v4l_mipicsi` / `hobot_isp_v4l2` /
  `pym_v4l_drv` / `gdc_v4l_drv` / `hobot_ynr_v4l2` / `vid_v4l2`）；
  `load_modules.sh` 负责停止 `isp_service`、卸载系统默认 HBN 相机栈并加载 V4L2 栈
- 同步：MAX96712 由 LPWM0 channel 0 产生约 30 Hz 触发（运行期周期 33,333,000 ns、
  高电平 10,000 ns），经 GMSL2 backchannel 送到 4× MAX96717 MFP8
- 形式：**二进制驱动包**，不含源码、SDK、ROS2 节点、深度算法或标定文件

> 目录按仓库槽位命名为 `四目isx031`。本包包含整板 DTB、3 个内核模块以及
> HBN → V4L2 相机栈切换脚本；系统默认 HBN 相机栈不会自动切到 V4L2，
> **每次重启后都需要运行一次 `driver/load_modules.sh`**。

## 1. 包内容

| 路径 | 说明 |
|---|---|
| `driver/ko/max96712.ko` | MAX96712 GMSL 解串器驱动 |
| `driver/ko/max96717.ko` | MAX96717 GMSL 串行器驱动 |
| `driver/ko/isx031.ko` | ISX031 sensor 驱动 |
| `driver/dtb/rdk-s600-mcb-v0p2.dtb` | RDK S600 MCB V0p2 整板设备树（含四目 ISX031 拓扑） |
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

- 本包 3 个 `.ko` 来自 D-Robotics RDK S600 SDK 5.1.0 发布镜像的
  `debian/linux-image` 目录，模块 vermagic 构建号为
  `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty`，与验证板运行内核
  `uname -r` **完全一致**；同时带 D-Robotics 厂商 PKCS#7 签名（`sig_key`
  `43:93:63:7B:88:0A:BA:EB:F6:F5:17:51:A9:35:51:9A:09:85:4C:47`）。
- 虽然构建号一致，本包仍是**二进制交付包**，只绑定上述内核与系统包版本；
  内核、系统包或板卡配置变化后，应按目标版本 SDK 源码树重新构建、签名并重新上板
  验证，不能直接复用本包二进制。
- `driver/install.sh --force` 只跳过板型/内核版本检查，不会改变模块的 vermagic
  或签名绑定；版本不符时不要靠 `--force` 强行安装。

设备树说明（重要）：

- `driver/dtb/rdk-s600-mcb-v0p2.dtb` 是**整板 DTB**，不是 overlay。默认安装会备份
  现有 `/boot/hobot/rdk-s600-mcb-v0p2.dtb` 并替换为该文件；重启生效。
- 验证板系统镜像自带 DTB 与本包 DTB **逐字节一致**：293,281 字节，
  SHA256 `69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532`，
  MD5 `009b1a11e48d30b5f9e4979fbb197543`。验证板上
  `/boot/hobot/rdk-s600-mcb-v0p2.dtb` 与
  `/usr/lib/linux-image-rdk-s600/hobot/rdk-s600-mcb-v0p2.dtb` 相同。也就是说，
  本包不涉及 S100P ISX031 包那种“旧 PHY 参数 1200/4800”问题；该镜像自带的
  ISX031 拓扑已经使用 `phy_speed=2500`、MIPI `lane-rate=10000`、LPWM0 ch0
  33,333,000 ns 触发。
- 仍随包提供整板 DTB，用于保证目标板具备同一套 ISX031 拓扑；安装脚本保留备份与
  回滚流程。若目标板已有其他自定义 DTB 修改（HDMI、40-pin、其他外设或以太网），
  不要直接覆盖；需合并后使用 `sudo ./driver/install.sh --no-dtb`（仅适用于板端
  已包含同一套 ISX031 拓扑的情况）。
- 安装脚本只备份并替换 DTB，不修改 `/boot/extlinux/extlinux.conf`。S600 启动项
  使用 `domufdt`（不是 `fdt`），预检会确认存在
  `domufdt /hobot/rdk-s600-mcb-v0p2.dtb`。

## 3. 快速开始

### 3.1 预检

```sh
cd 四目isx031
./preflight.sh
./driver/install.sh --check
```

`preflight.sh` 只读；`install.sh --check` 也只检查平台、文件、签名、依赖，不写系统。
安装前出现“尚未安装”“HBN 正在运行”“尚无 /dev/video*”等 WARN 属正常，不应有 FAIL。
若验证板已有本地开机服务加载 V4L2 栈并占用视频节点，预检可能出现
`isp_service 未运行`、`视频节点被占用` 等 WARN，需在取流前释放节点。

### 3.2 安装

```sh
sudo ./driver/install.sh
```

脚本会：

1. 校验 aarch64、板型 `D-Robotics RDK S600 MCB V0p2`、内核版本、包文件、模块
   vermagic/签名与系统依赖；
2. 将已有的 `updates/` 同名模块和 `/boot/hobot/rdk-s600-mcb-v0p2.dtb` 备份到
   `driver/backup/<时间戳>/`，首次安装另存一份 `driver/backup/pre-install/`；
3. 若发现系统内核树中自带同名 `max96712/max96717/isx031.ko`，打印 WARN；
   `updates/` 优先级更高，`depmod` 后使用新装版本；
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

重启后（每次重启都要执行）：

```sh
cd 四目isx031
sudo ./driver/load_modules.sh
```

脚本行为：

1. 停止 `isp_service`；
2. 卸载系统默认 HBN 相机模块
   （`hobot_isp` / `hobot_cim` / `hobot_mipidbg` / `hobot_mipicsi` /
   `hobot_pym_jplus` / `hobot_gdc` / `hobot_ynr`，最多重试 3 轮）；
3. 仅在 HBN 切换路径清理残留的旧 V4L2 模块，并卸载 `isx031`、`max96717`、
   `max96712`（逆序）；
4. 设置 `hobot_camsys_adapter` 的 `mops=ion`；
5. 依次加载 `max96712` → `max96717` → `isx031`，再加载 V4L2 相机模块
   （`videobuf2-*`、`v4l2-mem2mem`、`v4l_mipicsi`、`v4l2_cim`、
   `hobot_isp_v4l2`、`pym_v4l_drv`、`gdc_v4l_drv`、`hobot_ynr_v4l2`），
   最后 `modprobe vid_v4l2 scene=0`；
6. 最多等待 15 秒，确认 4 个 `isx031` subdev（`0-0011..0-0014`）已绑定且
   4 个 1920×1536 NV16 视频节点就绪；必要时绑定 `mipi_host*` 到 `v4l-csi`；
7. 启动 `isp_service`（可用 `--no-isp-service` 跳过）。

若当前已经是就绪的 V4L2 状态且 HBN 未加载，脚本只做检查并跳过切换，不会重复
卸载/重载模块。

> **不要在运行中手工卸载/重载 V4L2 平台驱动**（如 `gdc_v4l_drv`）。平台设备
> sysfs 残留会导致后续 probe 报 `-17`（`regdump` 重名），相机实体无法初始化且没有
> `/dev/video*`，只能 `sudo reboot` 后重新运行 `load_modules.sh` 恢复。

### 3.4 验证四路出流

```sh
for d in /dev/video2 /dev/video3 /dev/video4 /dev/video5; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

期望每路：

```text
Width/Height      : 1920/1536
Pixel Format      : 'NV16' (Y/UV 4:2:2)
Bytes per Line    : 1920
Size Image        : 5898240
```

并发采集各 30 帧（**必须显式带 `--set-fmt-video`**）：

```sh
for i in 2 3 4 5; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1920,height=1536,pixelformat=NV16 \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.raw" &
done
wait
ls -l /tmp/cam*.raw
md5sum /tmp/cam*.raw
```

每帧 1920×1536×2 = 5,898,240 字节；30 帧应为 176,947,200 字节。
四路内容应互不相同。省掉 `--set-fmt-video` 时驱动默认打开格式为 32×32、
`sizeimage=0`，`v4l2-ctl` 会报 `VIDIOC_REQBUFS returned -1 (Invalid argument)`。

注意：

- **开流后第 0 帧可能是黑帧**（Y=16、UV=128），第 1 帧起为有效图像；做图像统计
  或算法输入时请丢弃首帧。2026-12-22 四路 30 帧并发复测中第 0 帧已为有效图像
  （Y 均值 110–113、UV 均值约 128–129），不能依赖首帧是否黑来判断出流是否正常。
- **不要用 4×300 帧写文件来测帧率**：四路 300 帧约 7.08 GB，超过板载存储写入
  带宽时会因 buffer 回压出现掉帧，这是存储瓶颈，不是相机帧率。测帧率请用
  `--stream-to=/dev/null`，或只落盘较少帧数（如 30 帧）。

## 4. 节点映射

本机实测的物理链路映射：

| 链路 | MAX96717 设备树节点 | 串行器运行地址 | V4L2 sensor subdev | VC | MIPI / CIM | devnode |
|---|---|---|---|---|---|---|
| A（link0） | `max96717_a@41`（`link-port=0`） | `0-0041` | `isx031 0-0011` | 0 | `mipi_host0-0` / `cim0-0` | `/dev/video2` |
| B（link1） | `max96717_b@42`（`link-port=1`） | `0-0042` | `isx031 0-0012` | 1 | `mipi_host0-1` / `cim0-1` | `/dev/video3` |
| C（link2） | `max96717_c@43`（`link-port=2`） | `0-0043` | `isx031 0-0013` | 2 | `mipi_host0-2` / `cim0-2` | `/dev/video4` |
| D（link3） | `max96717_d@44`（`link-port=3`） | `0-0044` | `isx031 0-0014` | 3 | `mipi_host0-3` / `cim0-3` | `/dev/video5` |

- 设备树包含 5 个 MAX96717 节点：`max96717_prim@40`（`is-prim-ser`，主串行器
  访问节点，运行地址 `0-0040`）以及 4 个相机链路节点
  `max96717_a@41` / `b@42` / `c@43` / `d@44`（`link-port=0..3`、`rx_index=0`）。
- dmesg 中 4 条 GMSL link 全部锁定：`link 0x1/0x2/0x4/0x8 locked`；对应
  `max96712 link` 映射到 `0-0041` / `0-0042` / `0-0043` / `0-0044`。
- ISX031 的实际 I2C 地址为 `0x1a`（四颗共用）；Linux V4L2 subdev 名为
  `isx031 0-0011..0-0014`，驱动通过对应 MAX96717 链路访问，数据格式
  `data_type=0x1e`、4-lane、VC0..3；mfp 配置 `mfp-reset=0`、`mfp-trigger=8`、
  `mfp-flash=3`。
- 加载后 `/dev/video0`、`/dev/video1` 以及 `/dev/video6..17` 也会存在，但不是
  ISX031 的 1920×1536 NV16 节点（未使用/其他 video 节点），不要用来采集。
- `/dev/videoN` 编号由 Linux 分配，**不等于**设备树中的 A/B/C/D 顺序。换线束、
  换接插件或改 DTB 后，以 `media-ctl -p -d /dev/media0` 为准：

```text
isx031 0-0011 -> mipi_host0-0 -> cim0-0 -> vs-video2 (/dev/video2)
isx031 0-0012 -> mipi_host0-1 -> cim0-1 -> vs-video3 (/dev/video3)
isx031 0-0013 -> mipi_host0-2 -> cim0-2 -> vs-video4 (/dev/video4)
isx031 0-0014 -> mipi_host0-3 -> cim0-3 -> vs-video5 (/dev/video5)
```

- 采集端按 **1920×1536 / NV16 / Size Image 5898240** 配置。

## 5. FSYNC 同步

```text
MAX96712 内部触发（LPWM0 channel 0，period 33,333,000 ns，duty 10,000 ns，约 30 Hz）
  └─ GMSL2 backchannel 广播到 4× MAX96717
       └─ 串行器 MFP8（GPIO_RX_GMSL）→ ISX031 触发输入
```

- 设备树配置：`max96712@29` 下 `soc_trig_pin = 5`，
  `pwms = <&lpwm0 0 33333000 20000>`（LPWM0 channel 0，周期 33,333,000 ns），
  `trig_src = 0`，`trig_mode = 1`，`phy_speed = 2500`；ISX031 节点
  `mfp-reset = 0`、`mfp-trigger = 8`、`mfp-flash = 3`。
- dmesg 应出现（上板实测）：

```text
max96712 0-0029: max96712_trigger_cfg set lpwm sync period=33333000ns, duty=10000ns, calculate offset=10us
max96712 0-0029: max96712_trigger_cfg set lpwm trig_src=0, trig_mode=1
max96717 0-0041..0-0044: max96717_mfp_cfg gpio_index:8, gpio_id:1, GPIO_RX_GMSL mode
max96712 0-0029: max96712_mfp_cfg tx_mode port:0..3, gpio_index:5,gpio_id:1
max96712 0-0029: max96712_trigger_cfg period(33333000ns) and duty(10000ns) has configed
max96712 0-0029: max96712 force stream on
mipi_host0-0..3 call isx031 0-0011..0-0014 s_stream, enable=1
```

- 四路并发 `v4l2-ctl --verbose` 各 120 帧的 EOF 单调时间戳测量（详见
  [docs/VERIFICATION.md](docs/VERIFICATION.md)）：
  - 首次上板测量：四路同一帧时间戳最大-最小差值 0.875–0.905 ms（平均 0.889 ms），
    相对 `/dev/video2` 平均偏移约 +0.262 ms（video3）、-0.113 ms（video4）、
    -0.627 ms（video5），4 秒内标准差约 4–6 µs，帧间隔 33.334 ms；
  - 2026-12-22 交付复检（未重启、多次启停流后）5 轮复测：跨通道相位差
    5.95–6.52 ms（按 50 ms 错峰启动的一轮出现 video5 落后 1 帧，约 32.0 ms），
    单轮内标准差 2–4 µs，帧间隔 33.334 ms。
  - 两轮结果不一致，**不能把 <1 ms 作为保证值**；需冷重启后复测确认同步相位，
    详见 VERIFICATION 第 4、6 节。

## 6. 上板验证摘要（2026-12-22）

验证板：`D-Robotics RDK S600 MCB V0p2`，Ubuntu 24.04.3 LTS，内核
`6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty`。

| 项目 | 实测结果 |
|---|---|
| 节点 | `/dev/video2..5` 为 4 路 ISX031；`/dev/video0/1`、`/dev/video6..17` 为其他节点 |
| 格式 | 四路均 1920×1536 NV16，Bytes per Line 1920，Size Image 5,898,240 B |
| GMSL link | 四路全部锁定：`link 0x1/0x2/0x4/0x8 locked, lock time is 0ms` |
| 串行器 | 运行地址 `0-0041/0-0042/0-0043/0-0044`；另有主访问节点 `0-0040` |
| 相机栈 | V4L2 栈运行，HBN 0 个，`mops=ion`，subdev 4/4 |
| 并发采集 | 四路并发 30 帧落盘均为 176,947,200 B、MD5 互不相同；120 帧时间戳采集、GStreamer 各 60 帧均成功 |
| 首帧 | 四路 30 帧复测第 0 帧即为有效图像（Y 均值 110–113，UV 均值约 128–129）；仍建议应用丢弃首帧 |
| 同步 | 首次测量跨通道差 0.875–0.905 ms；复检 5 轮为 5.95–6.52 ms（错峰启动轮 32.0 ms），相位结论需冷重启复测（见 VERIFICATION） |
| GStreamer | 四路并发 60 帧，四个进程退出码 0 |
| 安装/回滚 | `install.sh`、就绪态 `load_modules.sh --no-isp-service` 与默认路径（启动 `isp_service`）、`uninstall.sh` 返回 0，回滚后板端恢复原状态 |
| 预检 | 安装前 0 FAIL / 5 WARN（未安装/未运行/节点占用为 WARN） |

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
- 验证板系统镜像自带 DTB 与本包 DTB 相同（SHA256 `69038e39...`），因此回滚后
  `/boot/hobot/rdk-s600-mcb-v0p2.dtb` 内容不变，仍含 ISX031 拓扑；HBN 默认相机栈
  可按系统默认流程启动，重新使用 V4L2 栈时需重新安装并加载驱动。
- 若首次安装前板端已手工替换过 DTB，`pre-install/` 保存的是当时的自定义 DTB；
  需要系统镜像 DTB 时请从系统镜像或
  `/usr/lib/linux-image-rdk-s600/hobot/rdk-s600-mcb-v0p2.dtb` 获取。

## 8. 故障排查

| 现象 | 处理 |
|---|---|
| `v4l2-ctl --stream-mmap` 报 `VIDIOC_REQBUFS returned -1 (Invalid argument)`，dmesg 有 `vid_queue_setup ... plane0 size0` / `vb2_core_reqbufs` WARN | 命令缺少 `--set-fmt-video=width=1920,height=1536,pixelformat=NV16`；驱动默认打开格式为 32×32，必须显式设置 |
| 重启后没有 `/dev/video2..5` | 未运行 `sudo ./driver/load_modules.sh`；系统默认启动 HBN 相机栈，每次重启后都要执行 |
| 取流时 dmesg 报 `cim0 ipi* ... timeout` / `ipi_drop` | 先确认 4 路是否同时被其他进程占用、是否有 `isx031 0-0011..14` 绑定；确认 DTB 运行态参数 `phy_speed=000009c4`、`mipi_host0` endpoint `lane-rate=00002710`，并检查 `dmesg \| grep -Ei 'max96712\|max96717\|isx031\|mipi_host'`。仅在确认属性缺失时才重装/重启，不要改驱动或降低帧率绕过 |
| `load_modules.sh` 报相机未就绪，dmesg 有 `gdc: probe ... failed with error -17` / `sysfs: cannot create duplicate filename .../regdump` | 运行中卸载/重载过 V4L2 平台驱动，sysfs 残留；`sudo reboot` 后重新运行 `load_modules.sh`，不要运行中重载 |
| 提示 HBN 模块仍在内存 | 先停止占用相机的进程，再运行 `sudo ./driver/load_modules.sh`；用 `lsmod \| grep -E 'hobot_isp\|hobot_cim\|hobot_mipidbg\|hobot_mipicsi\|hobot_pym_jplus\|hobot_gdc\|hobot_ynr'` 确认 |
| `modprobe` 报 `Invalid module format`、`Operation not permitted` 或签名错误 | 内核不是目标版本或模块签名异常；检查 `uname -r`、`modinfo -F vermagic driver/ko/isx031.ko`、`modinfo -F sig_key driver/ko/isx031.ko`；不要用 `--force` 硬装 |
| 只有部分 ISX031 节点 | 看 dmesg 的 `max96712 link 0x1/0x2/0x4/0x8 locked` 与 `max96717 0-0041..44`、`isx031_probe end`；检查供电、同轴线、接插件；不要手工重载 serdes 驱动 |
| 取流超时或节点被占用 | `fuser /dev/video*`；确认无其他采集进程占用；确认格式为 1920×1536 NV16 |
| 首帧图像可能全黑（Y=16、UV=128），后续帧正常 | 部分启动时序下第 0 帧可能为启动现象；本次复测第 0 帧为有效图像，做图像统计/算法时仍建议丢弃首帧 |
| `/dev/video0/1` 或 `/dev/video6..17` 没有目标格式 | 不是 ISX031 的 4 个 1920×1536 NV16 节点；使用 `media-ctl -p` 确认 `/dev/video2..5` 映射 |
| 需要整体检查 | `./preflight.sh`；`sudo ./driver/install.sh --check`；`media-ctl -p -d /dev/media0`；`dmesg \| grep -Ei 'isx031\|max96717\|max96712\|mipi_host\|v4l2_cim\|v4l_mipicsi' \| tail -n 80` |

**禁止** `rmmod`/重载 `max96712`、`max96717`，禁止对 serdes 设备做 sysfs
unbind/rebind；也禁止在运行中卸载/重载 V4L2 平台驱动。相机无节点时优先重启整机后
重新运行 `load_modules.sh`。

## 9. 已知风险与禁令

- **不要把 HBN 与 V4L2 两套相机栈同时使用。** 两者都占用 `mipi_host0`；只通过
  `load_modules.sh` 切换，切换后不要手工重新加载 HBN 模块。
- **不要手工 `rmmod`/重载 `max96712`/`max96717`，不要对 serdes 设备做 sysfs
  bind/unbind。** 也不要在运行中卸载/重载 V4L2 平台驱动（会导致 `gdc` probe `-17`，
  只能重启恢复）。
- **不要跨平台混用**：本包只适用于 D-Robotics RDK S600 MCB V0p2 + 指定内核/系统包；
  不能用于 RDK S100P、NVIDIA Jetson 或其他板卡，也不要把其他平台的 `.ko`/DTB 拿来
  替换。
- 安装脚本默认替换整板 DTB；目标板若有其他自定义设备树修改，请合并后使用
  `--no-dtb`，不要盲目覆盖。
- 不要在目标内核/系统包升级后继续使用本包旧二进制；模块签名和 vermagic 绑定
  需要按新版本 SDK 重编并重新验证。
- 本包不含 SDK、深度、标定、ROS2 或应用示例；不要套用其他平台/模组的标定或
  深度配置。
- 上板验证用 `.ko` 已确认无 `.debug_*` 段、无内部构建路径；不要用未剥离或带调试
  路径的构建产物替换发布包。
- 采集端必须按 V4L2 输出格式 **1920×1536 NV16** 配置；缺少 `--set-fmt-video`
  会导致 `REQBUFS` 失败。
- 采集图像时建议丢弃开流首帧（部分启动时序下可能为黑帧；本次复测第 0 帧有效）。
- **每次重启后都要运行 `load_modules.sh`**：默认启动流程会加载 HBN 相机栈，不会
  自动加载 V4L2 栈。

## 10. 验证状态

2026-12-22 在 D-Robotics RDK S600 MCB V0p2、Ubuntu 24.04.3 LTS、内核
`6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` 上完成：

- 最终交付包 `sha256sum -c checksums.txt` 全部 13 个文件 OK；
- 四路 `/dev/video2..5` 均为 1920×1536 NV16，每帧 5,898,240 字节；
- 四路 GMSL link 全部锁定，4 个 isx031 subdev 绑定，`mops=ion`；
- 四路并发各 30 帧落盘：四个文件均为 176,947,200 字节，MD5 互不相同；
- 四路并发 `v4l2-ctl` 各 120 帧与 GStreamer 各 60 帧成功；同步时间戳首次测量
  0.875–0.905 ms，交付复检 5 轮为 5.95–6.52 ms（详见 VERIFICATION）；
- `install.sh --check`、`install.sh`、就绪态 `load_modules.sh --no-isp-service`
  与默认路径（启动 `isp_service` 并成功四路取流）、`uninstall.sh` 均返回 0，
  回滚后板端恢复测试前状态；
- `preflight.sh` 只读预检 0 FAIL（5 条 WARN 为未安装/未运行/节点占用）；
- 验证后恢复板端 板端本地采集服务，四路在线、帧计数递增。

未覆盖项（详见 [docs/VERIFICATION.md](docs/VERIFICATION.md)）：重启后从默认 HBN
栈切换到 V4L2 栈的完整重启流程、冷重启后同步相位复测、30 分钟长时间稳定性、
不同载板/线束或模组个体差异。需要时请按应用场景补充验证。

版本与升级约束见 [docs/VERSION.md](docs/VERSION.md)，驱动细节见
[driver/README.md](driver/README.md)。
