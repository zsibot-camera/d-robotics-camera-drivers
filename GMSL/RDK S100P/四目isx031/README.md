# RDK S100P 四目 ISX031 驱动包

D-Robotics RDK S100P V1P0 上的四目 ISX031 GMSL2 相机驱动交付包：

- 拓扑：1× MAX96712 解串器（I2C-3 `0x29`）+ 4× MAX96717 串行器 + 4× ISX031
- 输出：四路 1920×1536 NV16（V4L2 输出格式），约 30 fps，可同时出流
- 相机栈：V4L2 相机栈（`v4l2_cim` / `v4l_mipicsi` / `hobot_isp_v4l2` /
  `pym_v4l_drv` / `gdc_v4l_drv` / `hobot_ynr_v4l2` / `vid_v4l2`）；
  `load_modules.sh` 负责停止 `isp_service`、卸载系统默认 HBN 相机栈并加载 V4L2 栈
- 同步：MAX96712 由 LPWM0 channel 2 产生约 30 Hz 触发（周期 33,333,000 ns、
  高电平 10,000 ns），经 GMSL2 backchannel 送到 4× MAX96717 MFP8
- 形式：**二进制驱动包**，不含源码、SDK、ROS2 节点、深度算法或标定文件

> 目录按仓库槽位命名为 `四目isx031`。本包实际包含整板 DTB 替换、3 个内核模块
> 以及 HBN → V4L2 相机栈切换脚本；系统默认 HBN 相机栈不会自动切到 V4L2，
> **每次重启后都需要运行一次 `driver/load_modules.sh`**。

## 1. 包内容

| 路径 | 说明 |
|---|---|
| `driver/ko/max96712.ko` | MAX96712 GMSL 解串器驱动 |
| `driver/ko/max96717.ko` | MAX96717 GMSL 串行器驱动 |
| `driver/ko/isx031.ko` | ISX031 sensor 驱动 |
| `driver/dtb/rdk-s100p-v1p0.dtb` | RDK S100P V1P0 整板设备树（含四目 ISX031 拓扑与板级调整） |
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
| 平台 | D-Robotics RDK S100P V1P0（`/proc/device-tree/model`） |
| 架构 | aarch64 |
| 系统 | Ubuntu 22.04（验证环境 22.04.5 LTS） |
| 内核 | `6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty`（`uname -r` 必须一致） |
| 系统包 | `hobot-camera`、`hobot-configs`、`hobot-multimedia` 均为 `4.0.5-*` |
| 模块签名 | 内核启用 `CONFIG_MODULE_SIG_FORCE=y`；本包 `.ko` 带 D-Robotics 厂商 PKCS#7 签名 |
| 工具 | `depmod`、`modinfo`、`modprobe`、`v4l2-ctl`、`media-ctl`、`isp_service`；建议 `fuser` |

关于内核绑定的说明（重要）：

- 本包 `.ko` 在 D-Robotics S100P SDK 4.0.5 源码树内构建，模块 vermagic 构建号为
  `6.1.158-rt58-DR-4.0.5-2610141148-g303a38-dirty-g1a67dd-dirty`，与板端运行内核
  （`...2608111109-g7bb74b-dirty-gd7fa6f-dirty`）的构建号不同。
- D-Robotics 内核关闭了 vermagic 严格校验，同时本包模块带有与板端内核一致的
  D-Robotics 厂商 PKCS#7 签名，因此在上述板端内核实测可加载运行。
  该机制**不是通用兼容保证**：内核、系统包或板卡配置变化后，应按目标版本 SDK
  源码树重新构建、签名并重新上板验证，不能直接复用本包二进制。
- `driver/install.sh --force` 只跳过板型/内核版本检查，不会改变模块的 vermagic
  或签名绑定；版本不符时不要靠 `--force` 强行安装。

设备树说明（重要）：

- `driver/dtb/rdk-s100p-v1p0.dtb` 是**整板 DTB**，不是 overlay。安装后会替换
  `/boot/hobot/rdk-s100p-v1p0.dtb`。
- 验证板系统镜像自带 DTB（`/boot/hobot/rdk-s100p-v1p0.dtb.orig`，与
  `/usr/lib/linux-image-rdk-s100/hobot/rdk-s100p-v1p0.dtb` 相同，153,446 字节，
  SHA256 `c515d72f77e6802feaabb08e38f06254d01b15858f14a5a04052fba4462e26f4`）
  已包含旧版 ISX031 节点，但 MIPI PHY 参数为 `phy_speed=1200` / `lane-rate=4800`，
  且没有 `gmsl-rate`、`init-addr`，并保留 `poc_en-gpios`。该配置在本板实际取流会
  触发 CIM `height error vcnt1024` / `ipi_drop`，无法稳定出流。
- 本包 DTB（153,645 字节，SHA256 `22c7cb22c7bbf2e61cc39c7b9f03dad2000fe579579c77cfc623807e467b46dc`）
  相对系统镜像 DTB 的语义差异：
  - `max96712@29`：`phy_speed` 1200 → 2500（`0x9c4`），增加 `gmsl-rate=3`，
    移除 `poc_en-gpios`（POC 供电由外部提供，不由该 GPIO 控制）；
  - 4× `max96717@40/@42/@43/@44`：增加 `gmsl-rate=3` 与 `init-addr=0x40`；
  - `mipi_host4` 四个 endpoint：`lane-rate` 4800 → 10000（`0x2710`）；
  - 板级调整：禁用 I2C0（`/soc/i2c@39420000`）上的 `tpt29554a@20`、
    `tpt29554a@24`、`tpt29555a@27` 与 `hdmi-bridge@2b`，移除 I2C0 的
    `pinctrl-1`（本板 I2C0 SCL 恒低，避免启动时 I2C 超时拖慢启动）。
  - 以太网/MDIO 节点未修改。
- 若目标板已有其他自定义 DTB 修改（HDMI、40-pin、其他外设或以太网），不要直接
  覆盖；需把本包相机节点与板级调整合并到目标 DTB，或确认目标 DTB 已包含同样的
  相机拓扑后使用 `sudo ./driver/install.sh --no-dtb`。
- 安装脚本只备份并替换 DTB，不修改 `/boot/extlinux/extlinux.conf`；预检会确认启动项
  仍为 `fdt /hobot/rdk-s100p-v1p0.dtb`。

## 3. 快速开始

### 3.1 预检

```sh
cd 四目isx031
./preflight.sh
./driver/install.sh --check
```

`preflight.sh` 只读；`install.sh --check` 也只检查平台、文件、签名、依赖，不写系统。
安装前出现“尚未安装”“HBN 正在运行”“尚无 /dev/video*”等 WARN 属正常，不应有 FAIL。

### 3.2 安装

```sh
sudo ./driver/install.sh
```

脚本会：

1. 校验 aarch64、板型 `D-Robotics RDK S100P V1P0`、内核版本、包文件、模块
   vermagic/签名与系统依赖；
2. 将已有的 `updates/` 同名模块和 `/boot/hobot/rdk-s100p-v1p0.dtb` 备份到
   `driver/backup/<时间戳>/`，首次安装另存一份 `driver/backup/pre-install/`；
3. 若发现系统内核树中自带同名 `max96712/max96717/isx031.ko`，打印 WARN；
   `updates/` 优先级更高，`depmod` 后使用新装版本；
4. 安装 3 个 `.ko` 到 `/lib/modules/<uname -r>/updates/`，安装 DTB 到
   `/boot/hobot/rdk-s100p-v1p0.dtb`；
5. 执行 `depmod -a`，并用 `modinfo -n` 确认 3 个模块都解析到 `updates/`。

如只更新模块、不改 DTB：

```sh
sudo ./driver/install.sh --no-dtb
```

仅适用于板端 DTB 已包含同一套 ISX031 拓扑（含 2500/10000 与 3G/0x40 配置）和
板级调整的情况。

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
6. 最多等待 15 秒，确认 4 个 `isx031` subdev（`3-0034..3-0037`）已绑定且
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
`sizeimage=0`，`v4l2-ctl` 会报 `VIDIOC_REQBUFS returned -1 (Invalid argument)`，
这是本驱动的预期行为。

注意：

- **开流后第 0 帧可能是黑帧**（Y=16、UV=128），第 1 帧起为有效图像；做图像统计
  或算法输入时请丢弃首帧。
- **不要用 4×300 帧写文件来测帧率**：四路 300 帧约 7.08 GB，超过板载存储写入
  带宽时会因 buffer 回压出现 `cim_config_next_frame_addr ... request buffer fail`，
  实测掉到约 2.4 fps，这是存储瓶颈，不是相机帧率。测帧率请用
  `--stream-to=/dev/null`，或只落盘较少帧数（如 30 帧）。
- 需要查看 `v4l2-ctl` 报告帧率时，可直接加 `--stream-to=/dev/null`；四路并发
  300 帧实测墙钟 10.208 s（最终包复检 11.227 s），`v4l2-ctl` 报告
  29.86 / 29.88 / 30.00 fps。

## 4. 节点映射

本机实测的物理链路映射：

| 链路 | MAX96717 设备树 reg | 上电地址 `init-addr` | 运行地址（dmesg） | V4L2 sensor subdev | VC | MIPI / CIM | devnode |
|---|---|---|---|---|---|---|---|
| A（link0） | `0x40` | `0x40` | `3-0040` | `isx031 3-0034` | 0 | `mipi_host4-0` / `cim4-0` | `/dev/video2` |
| B（link1） | `0x42` | `0x40` | `3-0042` | `isx031 3-0035` | 1 | `mipi_host4-1` / `cim4-1` | `/dev/video3` |
| C（link2） | `0x43` | `0x40` | `3-0043` | `isx031 3-0036` | 2 | `mipi_host4-2` / `cim4-2` | `/dev/video4` |
| D（link3） | `0x44` | `0x40` | `3-0044` | `isx031 3-0037` | 3 | `mipi_host4-3` / `cim4-3` | `/dev/video5` |

- 4 个 MAX96717 设备树节点（`max96717@40/42/43/44`）的 `init-addr` 均为 `0x40`
  （上电默认地址），驱动探测后映射到各自的运行地址 `0x40/0x42/0x43/0x44`。
- ISX031 的实际 I2C 地址为 `0x1a`（四颗共用）；Linux V4L2 subdev 名为
  `isx031 3-0034..3-0037`，驱动通过对应 MAX96717 链路访问，数据格式
  `data_type=0x1e`、4-lane、VC0..3；mfp 配置 `mfp-reset=0`、`mfp-trigger=8`、
  `mfp-flash=3`。
- 加载后 `/dev/video0`、`/dev/video1` 也会存在，但它们是未使用的 `cim0`/`cim1`
  节点，没有 1920×1536 NV16 格式（`--get-fmt-video` 无有效格式），不要用来采集。
- `/dev/videoN` 编号由 Linux 分配，**不等于**设备树中的 A/B/C/D 顺序。换线束、
  换接插件或改 DTB 后，以 `media-ctl -p -d /dev/media0` 为准：

```text
isx031 3-0034 -> mipi_host4-0 -> cim4-0 -> vs-video2 (/dev/video2)
isx031 3-0035 -> mipi_host4-1 -> cim4-1 -> vs-video3 (/dev/video3)
isx031 3-0036 -> mipi_host4-2 -> cim4-2 -> vs-video4 (/dev/video4)
isx031 3-0037 -> mipi_host4-3 -> cim4-3 -> vs-video5 (/dev/video5)
```

- 采集端按 **1920×1536 / NV16 / Size Image 5898240** 配置。

## 5. FSYNC 同步

```text
MAX96712 内部触发（LPWM0 channel 2，period 33,333,000 ns，duty 10,000 ns，约 30 Hz）
  └─ GMSL2 backchannel 广播到 4× MAX96717
       └─ 串行器 MFP8（GPIO_RX_GMSL）→ ISX031 触发输入
```

- 设备树配置：`soc_trig_pin = 5`，`pwms = lpwm0 channel 2 33333000ns/10000ns`，
  `trig_src = 0`，`trig_mode = 1`；ISX031 节点 `mfp-reset = 0`、`mfp-trigger = 8`、
  `mfp-flash = 3`。
- dmesg 应出现（上板实测）：

```text
max96712_trigger_cfg set lpwm sync period=33333000ns, duty=10000ns, calculate offset=10us
max96712_trigger_cfg set lpwm trig_src=0, trig_mode=1
max96717 3-0040..3-0044: max96717_mfp_cfg gpio_index:8, gpio_id:1, GPIO_RX_GMSL mode
max96712 3-0029: max96712_mfp_cfg tx_mode port:0..3, gpio_index:5,gpio_id:1
max96712 3-0029: max96712_trigger_cfg period(33333000ns) and duty(10000ns) has configed
max96712 3-0029: max96712 force stream on
mipi_host4-0..3 call isx031 3-0034..3-0037 s_stream, enable=1
```

- 本次验证只确认了上述触发/backchannel 配置日志；**未做四路帧时间戳同步精度测量**，
  需要同步指标时请按应用侧时间戳另行验证。

## 6. 上板验证摘要（2026-12-18）

验证板：`D-Robotics RDK S100P V1P0`，Ubuntu 22.04.5 LTS，内核
`6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty`。

| 项目 | 实测结果 |
|---|---|
| 节点 | `/dev/video2..5` 为 4 路 ISX031；`/dev/video0/1` 为未使用节点 |
| 格式 | 四路均 1920×1536 NV16，Bytes per Line 1920，Size Image 5,898,240 B |
| GMSL link | 四路全部锁定：`link 0x1/0x2/0x4/0x8 locked, lock time is 0ms` |
| 串行器 | 运行地址 `3-0040/3-0042/3-0043/3-0044`，init-addr `0x40`，gmsl-rate 3 Gbps |
| 相机栈 | `load_modules.sh` 卸载 7 个 HBN 模块；HBN 0 个、`mops=ion`、subdev 4/4、`isp_service` 运行 |
| 并发采集 | 四路各 30 帧 = 176,947,200 B；四路 MD5 互不相同；首帧为黑帧（Y=16/UV=128），第 1 帧起有效 |
| 帧率 | 四路并发各 300 帧到 `/dev/null`：墙钟 10.208 s（最终包复检 11.227 s），`v4l2-ctl` 报告 29.86/29.88/30.00 fps |
| 幂等性 | 就绪状态下再次运行 `load_modules.sh` 直接跳过切换，`isp_service` PID 不变 |
| 安装/回滚 | `install.sh`、`uninstall.sh`、重启后恢复 HBN（原厂 DTB c515）、重装均验证通过 |
| 预检 | 安装前 0 FAIL（只读检查）；最终包加载后 0 FAIL / 0 WARN |

完整证据见 [docs/VERIFICATION.md](docs/VERIFICATION.md)。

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
- 首次安装前请确认 `driver/backup/pre-install/` 里保存的是**本板安装前的 DTB**。
  验证板上首次安装前为系统镜像 DTB（153,446 字节，SHA256 `c515d72f...`），它本身
  已带有旧版 ISX031 节点（`phy_speed=1200`、`lane-rate=4800`），并不是无相机节点
  的原厂 DTB；回滚到该 DTB 后 HBN 默认栈可用，但不适合 V4L2 取流。若首次安装前
  板端已手工替换过 DTB，`pre-install/` 保存的是当时的自定义 DTB，不是系统镜像 DTB；
  需要系统镜像 DTB 时请从 `/usr/lib/linux-image-rdk-s100/hobot/rdk-s100p-v1p0.dtb`
  或系统升级包获取。

## 8. 故障排查

| 现象 | 处理 |
|---|---|
| `v4l2-ctl --stream-mmap` 报 `VIDIOC_REQBUFS returned -1 (Invalid argument)`，dmesg 有 `vid_queue_setup ... plane0 size0` / `vb2_core_reqbufs` WARN | 命令缺少 `--set-fmt-video=width=1920,height=1536,pixelformat=NV16`；驱动默认打开格式为 32×32，必须显式设置 |
| 重启后没有 `/dev/video2..5`，只有 `/dev/video0/1` | 未运行 `sudo ./driver/load_modules.sh`；系统默认启动 HBN 相机栈，每次重启后都要执行 |
| 取流时 dmesg 报 `cim4 ipi0 height error vcnt1024`、`ipi_drop. overflow`、`bndry_frm_fatal`、`cim_s_stream wait sensor frame end failed` | 运行态 DTB 仍是旧参数 `phy_speed=1200` / `lane-rate=4800`；检查 `/proc/device-tree/soc/i2c@39450000/max96712@29/phy_speed` 应为 `000009c4`、`mipi_host@0x37C20000/ports/port@0/endpoint/lane-rate` 应为 `00002710`；重新安装本包 DTB 并重启 |
| `load_modules.sh` 报相机未就绪，dmesg 有 `gdc: probe ... failed with error -17` / `sysfs: cannot create duplicate filename .../regdump` | 运行中卸载/重载过 V4L2 平台驱动，sysfs 残留；`sudo reboot` 后重新运行 `load_modules.sh`，不要运行中重载 |
| 提示 HBN 模块仍在内存 | 先停止占用相机的进程，再运行 `sudo ./driver/load_modules.sh`；用 `lsmod \| grep -E 'hobot_isp\|hobot_cim\|hobot_mipidbg\|hobot_mipicsi\|hobot_pym_jplus\|hobot_gdc\|hobot_ynr'` 确认 |
| `modprobe` 报 `Invalid module format`、`Operation not permitted` 或签名错误 | 内核不是目标版本或模块签名异常；检查 `uname -r`、`modinfo -F vermagic driver/ko/isx031.ko`、`modinfo -F sig_key driver/ko/isx031.ko`；不要用 `--force` 硬装 |
| 只有部分 ISX031 节点 | 看 dmesg 的 `max96712 link 0x1/0x2/0x4/0x8 locked` 与 `max96717 3-0040..44`、`isx031_probe end`；检查供电、同轴线、接插件；不要手工重载 serdes 驱动 |
| 取流超时或节点被占用 | `fuser /dev/video*`；确认无其他采集进程占用；确认格式为 1920×1536 NV16 |
| 首帧图像全黑（Y=16、UV=128），后续帧正常 | 开流后第 0 帧的启动现象，四路均出现；做图像统计/算法时丢弃首帧 |
| 4×300 帧写文件时帧率只有约 2.4 fps，dmesg 报 `cim_config_next_frame_addr ... request buffer fail` | 7.08 GB 写盘超过板载存储带宽导致 buffer 回压；测帧率用 `--stream-to=/dev/null`，或减少落盘帧数 |
| 重启后 eth0 无数据（链路显示 Up 但 SSH/路由不通） | 观察 dmesg：`serdes phy rx link up fail`、`hobot_gmac 330f0000.ethernet eth0: eth_mac_config, sgmii config failed`。该板偶发 SGMII 启动竞争（OG02B10 验证期间 4 次重启出现 2 次，本包未改以太网节点），串口执行 `sudo ip link set eth0 down; sleep 1; sudo ip link set eth0 up` 可恢复 |
| 开机 dmesg 出现 `isx031 3-003x: isx031_init parse dt failed` | 启动阶段 udev 在 HBN 环境下自动加载了 `updates/` 的 `isx031`，解析 HBN 节点失败，属预期噪声；运行 `load_modules.sh` 后正常 |
| `/dev/video0/1` 存在但 `--get-fmt-video` 没有 1920×1536 NV16 | 是未使用的 `cim0`/`cim1` 节点；使用 `/dev/video2..5`，并用 `media-ctl -p -d /dev/media0` 确认映射 |
| 需要整体检查 | `./preflight.sh`；`sudo ./driver/install.sh --check`；`media-ctl -p -d /dev/media0`；`dmesg \| grep -Ei 'isx031\|max96717\|max96712\|v4l2_cim\|v4l_mipicsi' \| tail -n 80` |

**禁止** `rmmod`/重载 `max96712`、`max96717`，禁止对 serdes 设备做 sysfs
unbind/rebind；也禁止在运行中卸载/重载 V4L2 平台驱动。相机无节点时优先重启整机后
重新运行 `load_modules.sh`。

## 9. 已知风险与禁令

- **不要把 HBN 与 V4L2 两套相机栈同时使用。** 两者都占用 `mipi_host4`；只通过
  `load_modules.sh` 切换，切换后不要手工重新加载 HBN 模块。
- **不要手工 `rmmod`/重载 `max96712`/`max96717`，不要对 serdes 设备做 sysfs
  bind/unbind。** 也不要在运行中卸载/重载 V4L2 平台驱动（会导致 `gdc` probe `-17`，
  只能重启恢复）。
- **不要跨平台混用**：本包只适用于 D-Robotics RDK S100P V1P0 + 指定内核/系统包；
  不能用于 RDK S600、NVIDIA Jetson 或其他板卡，也不要把其他平台的 `.ko`/DTB 拿来
  替换。
- 安装脚本默认替换整板 DTB（含 I2C0/HDMI/POC 板级调整）；目标板若有其他自定义
  设备树修改，请合并后使用 `--no-dtb`，不要盲目覆盖。
- 不要在目标内核/系统包升级后继续使用本包旧二进制；模块签名和 vermagic 绑定
  需要按新版本 SDK 重编并重新验证。
- 本包不含 SDK、深度、标定、ROS2 或应用示例；不要套用其他平台/模组的标定或
  深度配置。
- 上板验证用 `.ko` 已确认无 `.debug_*` 段、无内部构建路径；不要用未剥离或带调试
  路径的构建产物替换发布包。
- 采集端必须按 V4L2 输出格式 **1920×1536 NV16** 配置；缺少 `--set-fmt-video`
  会导致 `REQBUFS` 失败。
- 采集图像时丢弃开流首帧（黑帧）。
- **每次重启后都要运行 `load_modules.sh`**：默认启动流程会加载 HBN 相机栈，不会
  自动加载 V4L2 栈。

## 10. 验证状态

2026-12-18 在 D-Robotics RDK S100P V1P0、Ubuntu 22.04.5 LTS、内核
`6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty` 上完成：

- 四路 `/dev/video2..5` 均为 1920×1536 NV16，每帧 5,898,240 字节；
- `load_modules.sh` 成功卸载 7 个 HBN 模块并加载 V4L2 相机栈，HBN 0 个、subdev 4/4、
  `mops=ion`、`isp_service` 运行；
- 四路各 30 帧并发全部完成，每路 176,947,200 字节，四路 MD5 互不相同；
- 四路并发各 300 帧到 `/dev/null`：墙钟 10.208 s（最终包复检 11.227 s），
  `v4l2-ctl` 报告 29.86 / 29.88 / 30.00 fps，无异常错误日志；
- 就绪状态下再次运行 `load_modules.sh` 幂等跳过；
- 安装 → 重启 → 加载 → 取流 → 卸载 → 重启恢复 HBN → 重装 → 加载 → 快速取流
  全流程通过；
- `preflight.sh` 安装前 0 FAIL，最终包加载后 0 FAIL / 0 WARN。

未覆盖项：四路帧时间戳同步精度、长时间（数千帧以上）稳定性、GStreamer/其他采集
框架、不同载板/线束或模组个体差异。需要时请按应用场景补充验证。

版本与升级约束见 [docs/VERSION.md](docs/VERSION.md)，驱动细节见
[driver/README.md](driver/README.md)。
