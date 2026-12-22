# 四目 ISX031 驱动安装说明（RDK S600）

本目录是 D-Robotics RDK S600 MCB V0p2 四目 ISX031 的二进制驱动安装部分。安装内容
和脚本行为与包根目录 [README](../README.md) 一致；本文件补充安装细节、加载/切换
流程和排障命令。

## 1. 文件

```text
driver/
├── ko/
│   ├── max96712.ko
│   ├── max96717.ko
│   └── isx031.ko
├── dtb/
│   └── rdk-s600-mcb-v0p2.dtb
├── install.sh
├── load_modules.sh
├── uninstall.sh
└── backup/              # 运行 install.sh 后生成，已加入 .gitignore
```

本包只安装上述 3 个模块和 1 个整板 DTB，不安装/覆盖系统自带的 V4L2 相机栈、
HBN 栈、`lpwm_sync`、`hobot_camsys_adapter` 等模块；这些由系统
`hobot-camera` / `hobot-multimedia` 提供。

`rdk-s600-mcb-v0p2.dtb` 是整板设备树（不是 overlay）。验证板系统镜像自带 DTB
与本包 DTB 逐字节一致（293,281 字节，SHA256
`69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532`），已包含
四目 ISX031 拓扑（`phy_speed=2500`、MIPI `lane-rate=10000`、LPWM0 ch0
33,333,000 ns 触发、`poc_en-gpios`/`pwdn-gpios` 等）。仍随包提供整板 DTB 并保留
备份/回滚流程；目标板若有其他自定义设备树修改，请先合并后使用 `--no-dtb`。

## 2. 环境

| 项目 | 要求 |
|---|---|
| 平台 | D-Robotics RDK S600 MCB V0p2 |
| 架构 | aarch64 |
| 系统 | Ubuntu 24.04（验证环境 24.04.3 LTS） |
| 内核 | `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` |
| 系统包 | `hobot-camera`、`hobot-configs`、`hobot-multimedia` 为 `5.0.1-*` |
| 工具 | `depmod`、`modinfo`、`modprobe`、`v4l2-ctl`、`media-ctl`、`isp_service`、`fuser` |

本包三个模块的 vermagic 构建号与运行内核构建号一致，均带 D-Robotics 厂商
PKCS#7 签名；详见包根 README 第 2 节和 [docs/VERSION.md](../docs/VERSION.md)。

## 3. 安装

```sh
sudo ./install.sh --check   # 只检查，不写系统
sudo ./install.sh           # 备份、安装模块和 DTB、depmod
sudo reboot
sudo ./load_modules.sh      # 卸载 HBN、加载 V4L2、确认 4 个节点
```

安装路径：

```text
/lib/modules/6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty/updates/max96712.ko
/lib/modules/6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty/updates/max96717.ko
/lib/modules/6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty/updates/isx031.ko
/boot/hobot/rdk-s600-mcb-v0p2.dtb
```

备份路径：

```text
driver/backup/<YYYYmmdd_HHMMSS>/   # 每次安装前的模块/DTB 快照（审计/单次回滚）
driver/backup/pre-install/         # 首次安装前快照；uninstall.sh 优先使用
```

安装脚本不会加载/卸载任何模块，也不会修改 `/boot/extlinux/extlinux.conf`。
S600 启动项使用 `domufdt`（不是 `fdt`），预检会确认存在：

```text
domufdt /hobot/rdk-s600-mcb-v0p2.dtb
```

系统内核树中若存在同名 `max96712/max96717/isx031.ko`（位于
`kernel/drivers/media/i2c/`），安装时会打印 WARN；`updates/` 优先级更高，
`depmod` 后 `modinfo -n` 必须指向 `updates/`，脚本会做这个确认。

### 3.1 DTB 安装规则

- 默认安装会备份现有 `/boot/hobot/rdk-s600-mcb-v0p2.dtb` 并替换为包内 DTB；重启生效。
- 验证板系统镜像自带 DTB 与本包 DTB 相同，**不存在** S100P ISX031 包那种旧 PHY
  参数（`phy_speed=1200` / `lane-rate=4800`）差异；系统镜像本身已经含可用 ISX031
  拓扑。预检会检查运行态 `max96712@29/phy_speed=000009c4`（2500）、
  `mipi_host0` port0..3 `lane-rate=00002710`（10000）。
- `--no-dtb` 只安装模块、不覆盖 DTB，适用于板端 DTB 已包含同一套 ISX031 拓扑或
  用户已合并自定义 DTB 修改的情况。
- 若安装前板端 DTB 已被手工替换，`backup/pre-install/rdk-s600-mcb-v0p2.dtb`
  保存的是当时那个 DTB；`uninstall.sh` 只能恢复到该快照。需要系统镜像 DTB 时可从
  `/usr/lib/linux-image-rdk-s600/hobot/rdk-s600-mcb-v0p2.dtb` 或系统升级包获取。
- 本包不备份/不修改 extlinux；`--no-dtb` 不会改变启动项。

### 3.2 跳过版本检查

`--force` 会跳过板型/内核版本检查，但**不会**改变模块的 vermagic、签名或 DTB
绑定。内核或系统包不一致时模块仍可能无法加载或运行异常，只建议在明确知道风险时
用于排查。

## 4. 加载与验证

```sh
sudo ./load_modules.sh
```

脚本流程：

1. 停止 `isp_service`（`pgrep -x isp_service` / `pkill -x isp_service`，最多等待
   4 秒，超时强制停止）；
2. 卸载系统默认 HBN 相机模块：`hobot_isp`、`hobot_cim`、`hobot_mipidbg`、
   `hobot_mipicsi`、`hobot_pym_jplus`、`hobot_gdc`、`hobot_ynr`，最多 3 轮；
   若仍有 HBN 模块驻留则失败退出并打印诊断；
3. 仅在 HBN 切换路径清理残留的旧 V4L2 模块，并逆序卸载 `isx031` → `max96717`
   → `max96712`（`videobuf2-*`、`v4l2-mem2mem` 不属于卸载列表）；
4. 写 `/sys/module/hobot_camsys_adapter/parameters/mops` 为 `ion`；
5. 加载 serdes/sensor：`max96712` → `max96717` → `isx031`；
6. 加载 V4L2 相机模块：`videobuf2-common`、`videobuf2-v4l2`、`videobuf2-memops`、
   `videobuf2-dma-contig`、`v4l2-mem2mem`、`v4l_mipicsi`、`v4l2_cim`、
   `hobot_isp_v4l2`、`pym_v4l_drv`、`gdc_v4l_drv`、`hobot_ynr_v4l2`，最后
   `modprobe vid_v4l2 scene=0`；
7. 最多等待 15 秒，确认 `isx031` subdev `0-0011..0-0014` 绑定 4/4 且
   1920×1536 NV16 视频节点 ≥ 4；没有节点时尝试把 `mipi_host*` 绑定到 `v4l-csi`；
8. 启动 `isp_service`（日志 `/tmp/isp_service.log`；`--no-isp-service` 可跳过）。

若当前已经是就绪的 V4L2 状态（HBN 为 0、V4L2 栈全部加载、subdev 4/4、视频节点
≥ 4），脚本直接打印摘要并退出，不会重复卸载/重载。

`lsmod` 把模块名中的连字符显示为下划线（如 `videobuf2_common`），脚本内部会做
归一化；手工检查时注意这一点。

手工检查：

```sh
lsmod | grep -E 'max96712|max96717|isx031|vid_v4l2|v4l2_cim|v4l_mipicsi|hobot_isp_v4l2|pym_v4l_drv|gdc_v4l_drv|hobot_ynr_v4l2'
lsmod | grep -E '^(hobot_isp|hobot_cim|hobot_mipidbg|hobot_mipicsi|hobot_pym_jplus|hobot_gdc|hobot_ynr) '
for d in /dev/video2 /dev/video3 /dev/video4 /dev/video5; do
    v4l2-ctl -d "$d" --get-fmt-video
done
media-ctl -p -d /dev/media0 | grep -E 'isx031|mipi_host0|cim0-|vs-video'
```

期望每路 `1920x1536`、`NV16`、`Bytes per Line 1920`、`Size Image 5898240`，
HBN 模块数为 0。并发采集示例见包根 README（必须带
`--set-fmt-video=width=1920,height=1536,pixelformat=NV16`）。

> 运行中卸载/重载 V4L2 平台驱动（如 `gdc_v4l_drv`）会导致平台设备 sysfs 残留，
> 再次 probe 报 `-17`（`regdump` 重名），相机实体无法初始化、没有 `/dev/video*`。
> 恢复方式只有 `sudo reboot` 后重新运行 `load_modules.sh`。

## 5. 节点映射

| 链路 | MAX96717 设备树节点 | 运行地址 | sensor subdev | VC | devnode |
|---|---|---|---|---|---|
| A（link0） | `max96717_a@41`（`link-port=0`） | `0-0041` | `isx031 0-0011` | 0 | `/dev/video2` |
| B（link1） | `max96717_b@42`（`link-port=1`） | `0-0042` | `isx031 0-0012` | 1 | `/dev/video3` |
| C（link2） | `max96717_c@43`（`link-port=2`） | `0-0043` | `isx031 0-0013` | 2 | `/dev/video4` |
| D（link3） | `max96717_d@44`（`link-port=3`） | `0-0044` | `isx031 0-0014` | 3 | `/dev/video5` |

- 设备树另有 `max96717_prim@40`（`is-prim-ser`，主串行器访问节点，运行地址 `0-0040`）；
  它不是单独的第 5 路相机。
- MIPI/CIM 通路：`isx031 0-0011..14` → `mipi_host0-0..3` → `cim0-0..3` →
  `vs-video2..5`（`/dev/video2..5`）。
- 加载后还会出现 `/dev/video0`、`/dev/video1` 以及 `/dev/video6..17`，它们没有
  1920×1536 NV16 格式，不要用于采集。
- 映射随 DTB、线束和接插件变化；需要固定映射时以 `media-ctl -p -d /dev/media0`
  或 dmesg 的 `find sensor_node=isx031_a@11 vc=0 ... isx031_d@14 vc=3` 为准。
- ISX031 实际 I2C 地址为 `0x1a`，四颗共用；V4L2 sensor subdev 为
  `isx031 0-0011..0-0014`，通过对应 MAX96717 链路访问，`data_type=0x1e`、4-lane。

## 6. 回滚

```sh
sudo ./uninstall.sh
sudo reboot
```

脚本优先恢复 `backup/pre-install/`（首次安装前快照），没有时恢复最近一次
`backup/<时间戳>/`，都没有时删除 `updates/` 下本包安装的 3 个模块。
DTB 只有备份中存在时才恢复，没有备份时保留当前启动 DTB，不会删除。

`uninstall.sh` 不会 `rmmod` 任何模块，也不会操作 sysfs bind/unbind；重启后系统恢复
默认 HBN 相机栈，`updates/` 目录为空时会被删除，`modinfo -n` 回到内核树
`kernel/drivers/media/i2c/` 下的系统模块。

回滚前确认 `backup/pre-install/rdk-s600-mcb-v0p2.dtb` 是安装前 DTB；验证板该 DTB
与包内 DTB 相同，回滚后仍含 ISX031 拓扑，HBN 默认栈可启动，重新使用 V4L2 出流需
重新安装并加载本包。

## 7. 故障排查

### 7.1 模块无法加载

```sh
uname -r
modinfo -F vermagic driver/ko/isx031.ko
modinfo -F sig_id driver/ko/isx031.ko
modinfo -F sig_key driver/ko/isx031.ko
modinfo -F depends driver/ko/max96712.ko
```

- 内核不是 `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty`：
  用目标版本 SDK 源码树重编并签名，不要直接复用。
- `Invalid module format` / 签名拒绝：确认 `CONFIG_MODULE_SIG_FORCE` 与厂商签名
  未被修改；不要用 `--force` 硬装。
- `max96712.ko` 依赖 `lpwm_sync`，确认系统模块可用。

### 7.2 没有节点或少于 4 路

```sh
sudo ./load_modules.sh
dmesg | grep -Ei 'isx031|max96717|max96712|v4l2_cim|v4l_mipicsi|mipi_host' | tail -n 80
media-ctl -p -d /dev/media0
```

检查：

- 是否执行过 `load_modules.sh`（每次重启后都要执行）；
- 4 条 GMSL link 是否锁定（`max96712 0-0029: max96712 link 0x1/0x2/0x4/0x8 locked`）；
- `isx031 0-0011..0014` subdev 是否绑定；
- 是否有其他进程占用节点：`fuser /dev/video*`；
- 模组供电、同轴线、接插件是否可靠。

**不要**通过 `rmmod`/重载 `max96712`/`max96717` 或 sysfs bind/unbind 来排查。

### 7.3 HBN 模块仍在内存

```sh
lsmod | grep -E '^(hobot_isp|hobot_cim|hobot_mipidbg|hobot_mipicsi|hobot_pym_jplus|hobot_gdc|hobot_ynr) '
```

先停止占用相机的进程（`isp_service` 或旧 V4L2 采集进程），再运行
`sudo ./load_modules.sh`。HBN 模块会占用 `mipi_host0`，只要还有一个未卸载，V4L2
就无法绑定。

### 7.4 运行中重载 V4L2 驱动后没有节点

dmesg 出现：

```text
sysfs: cannot create duplicate filename '/devices/platform/soc/.../gdc/regdump'
gdc: probe of ...gdc failed with error -17
vs-video vs-video.0: Entity type for entity ... was not initialized!
```

这是平台设备 sysfs 残留导致的 probe `-17`。不要继续手工重载；执行
`sudo reboot` 后重新运行 `sudo ./load_modules.sh`。

### 7.5 取流 `REQBUFS` 返回 `Invalid argument`

```text
VIDIOC_REQBUFS returned -1 (Invalid argument)
```

原因是命令缺少格式设置。驱动打开设备后的默认格式为 32×32、`sizeimage=0`，
`v4l2-ctl` 必须显式带：

```sh
--set-fmt-video=width=1920,height=1536,pixelformat=NV16
```

### 7.6 取流异常（`ipi_drop`/timeout）

先确认节点格式与占用：

```sh
od -An -tx1 /proc/device-tree/soc/i2c@34840000/max96712@29/phy_speed
od -An -tx1 /proc/device-tree/soc/mipi_host@0x37420000/ports/port@0/endpoint/lane-rate
fuser /dev/video2 /dev/video3 /dev/video4 /dev/video5
```

期望分别为 `000009c4`（2500）与 `00002710`（10000）。S600 的 `max96712@29` 没有
`gmsl-rate` 属性；不要把 S100P 的属性/DTB 直接套到 S600。若运行态属性不符，确认
安装的是本包 DTB（SHA256 `69038e39...`）并重启；不要通过改驱动或降低帧率绕过。

### 7.7 首帧可能全黑

开流后第 0 帧可能为 Y=16、UV=128 的受限范围黑帧，第 1 帧起为正常图像；
但 2026-12-22 四路 30 帧并发复测中第 0 帧已是有效图像（Y 均值 110–113、
UV 均值约 128–129），不能依赖首帧状态判断出流是否正常。应用做图像统计、标定
或算法输入时仍建议丢弃首帧。

### 7.8 节点被占用

`fuser /dev/video2 /dev/video3 /dev/video4 /dev/video5` 查看占用进程。停止占用
进程后再做并发取流；不要用宽泛的 `pkill -f` 误杀其他相机相关进程。

### 7.9 `/dev/video0/1` 或 `/dev/video6..17` 没有目标格式

它们不是 ISX031 的 1920×1536 NV16 节点；采集用 `/dev/video2..5`，并以
`media-ctl -p` 确认 `vs-video2..5` 映射。

## 8. 兼容性

| 项目 | 值 |
|---|---|
| 平台 | D-Robotics RDK S600 MCB V0p2 |
| 内核 | `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` |
| 模块 vermagic | `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty SMP preempt_rt mod_unload aarch64` |
| 模块签名 | `sig_id: PKCS#7`；`sig_key: 43:93:63:7B:88:0A:BA:EB:F6:F5:17:51:A9:35:51:9A:09:85:4C:47` |
| 模块依赖 | `max96712`：`lpwm_sync`；`max96717`：无；`isx031`：无 |
| DTB | `rdk-s600-mcb-v0p2.dtb`（整板 DTB），293,281 字节，SHA256 `69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532` |
| 相机栈 | V4L2 栈（需先卸载系统默认 HBN 栈）；每次重启后运行 `load_modules.sh` |
| 冲突 | HBN 相机栈、其他使用 `mipi_host0` 的相机拓扑、其他平台/板卡 DTB |

内核、系统包、DTB 或载板/线束变化后必须重新构建并重新上板验证，不能跨版本复用
二进制。详细版本矩阵见 [docs/VERSION.md](../docs/VERSION.md)，上板证据见
[docs/VERIFICATION.md](../docs/VERIFICATION.md)。
