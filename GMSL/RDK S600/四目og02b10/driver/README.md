# 四目 OG02B10 驱动安装说明（RDK S600）

本目录是 D-Robotics RDK S600 MCB V0p2 四目 OG02B10 的二进制驱动安装部分。安装内容
和脚本行为与包根目录 [README](../README.md) 一致；本文件补充安装细节、加载/切换
流程和排障命令。

## 1. 文件

```text
driver/
├── ko/
│   ├── max96712.ko
│   ├── max96717.ko
│   └── og02b10.ko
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

`rdk-s600-mcb-v0p2.dtb` 是整板设备树（不是 overlay）。包内 DTB 为 293,543 字节，
SHA256
`eec0880e2eebfa366af8e467aa2eb9eda9c8fea8901dc86beb34d8fef3a7c019`，
MD5 `858386505025ea2a50c33e70d69d07a1`，包含四目 OG02B10 拓扑
（`max96717_prim@42` / `max96717_a..d@43..46` 均带 `init-addr=0x42`、
`og02b10_a..d@11..14`、`addr=0x20`、1600×1301、2-lane、`mfp-reset=5`、
`mfp-trigger=7`、`mfp-flash=0xffffffff`、`mipi_host0` `lane-rate=10000`、
`mipi_host1`/I2C-1 相机节点 disabled、`phy_speed=2500`、LPWM0 ch0
33,333,000 ns 触发）。验证板系统镜像自带 DTB
`/usr/lib/linux-image-rdk-s600/hobot/rdk-s600-mcb-v0p2.dtb` 是 S600 四目 ISX031
拓扑（293,281 字节，SHA256
`69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532`），与本包
DTB 不同；安装本包会备份并替换 `/boot/hobot/rdk-s600-mcb-v0p2.dtb`，回滚时恢复
安装前备份。目标板若有其他自定义设备树修改，请先合并后使用 `--no-dtb`。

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
PKCS#7 签名。`max96712.ko`（40,833 B，SHA256 `a70489c2...`）和 `max96717.ko`
（26,481 B，SHA256 `c9783a40...`）与验证板系统内核树
`kernel/drivers/media/i2c/` 同名模块逐字节一致；`og02b10.ko`（30,713 B，SHA256
`3c1c5de8...`）使用匹配的 RDK S600 SDK 5.1.0 内核源码树构建、`--strip-debug`
剥离并带厂商签名，系统内核树中没有 `og02b10.ko`。详见包根 README 第 2 节和
[docs/VERSION.md](../docs/VERSION.md)。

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
/lib/modules/6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty/updates/og02b10.ko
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

系统内核树中若存在同名 `max96712/max96717.ko`（位于
`kernel/drivers/media/i2c/`），安装时会打印 WARN；`updates/` 优先级更高，
`depmod` 后 `modinfo -n` 必须指向 `updates/`，脚本会做这个确认。

### 3.1 DTB 安装规则

- 默认安装会备份现有 `/boot/hobot/rdk-s600-mcb-v0p2.dtb` 并替换为包内 DTB；重启生效。
- 验证板系统镜像自带 DTB 是 S600 ISX031 拓扑（SHA256 `69038e39...`），与本包
  OG02B10 DTB（SHA256 `eec0880e...`）不同；安装后运行态设备树必须包含 OG02B10
  节点。预检会检查 `max96712@29` 的 `phy_speed=000009c4`（2500）、
  `prim@42`/`a..d@43..46` 的 `init-addr=00000042`、`og02b10` 节点的 `addr=0x20`
  与 1600×1301/2-lane/MFP 参数、`mipi_host0` port0..3 `lane-rate=00002710`
  （10000）以及 I2C-1 同名相机节点全部 `disabled`。
- `--no-dtb` 只安装模块、不覆盖 DTB，适用于板端 DTB 已包含同一套 OG02B10 拓扑或
  用户已合并自定义 DTB 修改的情况。
- 若安装前板端 DTB 已被手工替换，`backup/pre-install/rdk-s600-mcb-v0p2.dtb`
  保存的是当时那个 DTB；`uninstall.sh` 只能恢复到该快照。需要系统镜像 DTB 时可从
  `/usr/lib/linux-image-rdk-s600/hobot/rdk-s600-mcb-v0p2.dtb` 或系统升级包获取。
- S600 OG02B10 与 S600 ISX031 两个包的 DTB 替换同一路径，不能同时安装；切换模组
  前先对旧包执行 `uninstall.sh` 并重启。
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
3. 仅在 HBN 切换路径清理残留的旧 V4L2 模块，并卸载 `og02b10`；**不卸载
   `max96717`/`max96712`**（本 RT 内核运行中 `rmmod` serdes 会在
   `i2c_unregister_device()` 触发 `rtmutex deadlock`；脚本复用已加载 serdes，
   缺少时再 `modprobe`；`videobuf2-*`、`v4l2-mem2mem` 不属于卸载列表）；
4. 写 `/sys/module/hobot_camsys_adapter/parameters/mops` 为 `ion`；
5. 加载 serdes/sensor：`max96712` → `max96717` → `og02b10`；**等待 4 个
   `og02b10` i2c 设备（`0-0011..0-0014`）全部绑定（最多 15 秒）**，未达到 4/4
   直接失败退出（`vid_v4l2` probe 只做一次 sensor 快照，不能在绑定完成前加载
   V4L2 栈）；
6. 加载 V4L2 相机模块：`videobuf2-common`、`videobuf2-v4l2`、`videobuf2-memops`、
   `videobuf2-dma-contig`、`v4l2-mem2mem`、`v4l_mipicsi`、`v4l2_cim`、
   `hobot_isp_v4l2`、`pym_v4l_drv`、`gdc_v4l_drv`、`hobot_ynr_v4l2`，最后
   `modprobe vid_v4l2 scene=0`；
7. 最多等待 15 秒，确认 `og02b10` subdev `0-0011..0-0014` 绑定 4/4 且
   1600×1302 NV16 视频节点 ≥ 4；没有节点时尝试把 `mipi_host*` 绑定到 `v4l-csi`；
8. 启动 `isp_service`（日志 `/tmp/isp_service.log`；`--no-isp-service` 可跳过）。

若当前已经是就绪的 V4L2 状态（HBN 为 0、V4L2 栈全部加载、subdev 4/4、视频节点
≥ 4），脚本直接打印摘要并退出，不会重复卸载/重载。

`lsmod` 把模块名中的连字符显示为下划线（如 `videobuf2_common`），脚本内部会做
归一化；手工检查时注意这一点。

手工检查：

```sh
lsmod | grep -E 'max96712|max96717|og02b10|vid_v4l2|v4l2_cim|v4l_mipicsi|hobot_isp_v4l2|pym_v4l_drv|gdc_v4l_drv|hobot_ynr_v4l2'
lsmod | grep -E '^(hobot_isp|hobot_cim|hobot_mipidbg|hobot_mipicsi|hobot_pym_jplus|hobot_gdc|hobot_ynr) '
for d in /dev/video2 /dev/video3 /dev/video4 /dev/video5; do
    v4l2-ctl -d "$d" --get-fmt-video
done
media-ctl -p -d /dev/media0 | grep -E 'og02b10|mipi_host0|cim0-|vs-video'
```

期望每路 `1600x1302`、`NV16`、`Bytes per Line 1600`、`Size Image 4166400`，
HBN 模块数为 0。并发采集示例见包根 README（必须带
`--set-fmt-video=width=1600,height=1302,pixelformat=NV16`）。

> 运行中卸载/重载 V4L2 平台驱动（如 `gdc_v4l_drv`）会导致平台设备 sysfs 残留，
> 再次 probe 报 `-17`（`regdump` 重名），相机实体无法初始化、没有 `/dev/video*`。
> 恢复方式只有 `sudo reboot` 后重新运行 `load_modules.sh`。
>
> 不要在取流/soak 进行中运行 `preflight.sh` 或其他会打开/探测 `/dev/video*` 的
> 命令；并发探测曾在本板导致四路卡死并触发内核 panic（见
> [docs/VERIFICATION.md](../docs/VERIFICATION.md) 第 5 节）。

## 5. 节点映射

| 链路 | MAX96717 设备树节点 | 运行地址 | sensor subdev | VC | devnode |
|---|---|---|---|---|---|
| A（link0） | `max96717_a@43`（`link-port=0`） | `0-0043` | `og02b10 0-0011` | 0 | `/dev/video2` |
| B（link1） | `max96717_b@44`（`link-port=1`） | `0-0044` | `og02b10 0-0012` | 1 | `/dev/video3` |
| C（link2） | `max96717_c@45`（`link-port=2`） | `0-0045` | `og02b10 0-0013` | 2 | `/dev/video4` |
| D（link3） | `max96717_d@46`（`link-port=3`） | `0-0046` | `og02b10 0-0014` | 3 | `/dev/video5` |

- 设备树另有 `max96717_prim@42`（`is-prim-ser`、`init-addr=0x42`，主串行器访问
  节点，运行地址 `0-0042`）；它不是单独的第 5 路相机。
- MIPI/CIM 通路：`og02b10 0-0011..14` → `mipi_host0-0..3` → `cim0-0..3` →
  `vs-video2..5`（`/dev/video2..5`）。
- 加载后还会出现 `/dev/video0`、`/dev/video1` 以及 `/dev/video6..17`，它们没有
  1600×1302 NV16 格式，不要用于采集。
- 映射随 DTB、线束和接插件变化；需要固定映射时以 `media-ctl -p -d /dev/media0`
  或 dmesg 的 `find sensor_node=og02b10_a@11 vc=0 ... og02b10_d@14 vc=3` 为准。
- OG02B10 实际 I2C 地址为 `0x20`，四颗共用；V4L2 sensor subdev 为
  `og02b10 0-0011..0-0014`，通过对应 MAX96717 链路访问，`data_type=0x1e`；
  设备树 `lane_num=2`（MAX96717 日志 `2lane`），`mipi_host0` endpoint
  `lane-rate=10000`、`data-lanes=1 2 3 4`。
- `max96717_a..d@43..46` 的 `init-addr` 均为 `0x42`，运行地址分别为
  `0-0043..0-0046`；主访问节点 `0-0042`。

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
`kernel/drivers/media/i2c/` 下的系统模块（系统内核树没有 `og02b10.ko`，
`modinfo -n og02b10` 会回到找不到/无模块状态）。

回滚前确认 `backup/pre-install/rdk-s600-mcb-v0p2.dtb` 是安装前 DTB；验证板该 DTB
是系统镜像的 S600 ISX031 DTB（SHA256 `69038e39...`），回滚后 `/boot` 恢复该 DTB，
HBN 默认栈可启动；重新使用 OG02B10 V4L2 出流需重新安装本包并加载。

## 7. 故障排查

### 7.1 模块无法加载

```sh
uname -r
modinfo -F vermagic driver/ko/og02b10.ko
modinfo -F sig_id driver/ko/og02b10.ko
modinfo -F sig_key driver/ko/og02b10.ko
modinfo -F depends driver/ko/max96712.ko
```

- 内核不是 `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty`：
  用目标版本 SDK 源码树重编并签名，不要直接复用。
- `Invalid module format` / 签名拒绝：确认 `CONFIG_MODULE_SIG_FORCE` 与厂商签名
  未被修改；不要用 `--force` 硬装。
- `max96712.ko` 依赖 `lpwm_sync`，确认系统模块可用。
- 运行中 `rmmod max96717/max96712` 会在本 RT 内核触发 `rtmutex deadlock`；不要
  通过卸载重载 serdes 排查，必要时重启整机。

### 7.2 没有节点或少于 4 路

```sh
sudo ./load_modules.sh
dmesg | grep -Ei 'og02b10|max96717|max96712|v4l2_cim|v4l_mipicsi|mipi_host' | tail -n 80
media-ctl -p -d /dev/media0
```

检查：

- 是否执行过 `load_modules.sh`（每次重启后都要执行）；
- 4 条 GMSL link 是否锁定（`max96712 0-0029: max96712 link 0x1/0x2/0x4/0x8 locked`，
  对应 `0-0043/0-0044/0-0045/0-0046`）；
- `og02b10 0-0011..0014` subdev 是否绑定（4/4）；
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
--set-fmt-video=width=1600,height=1302,pixelformat=NV16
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
安装的是本包 DTB（SHA256 `eec0880e...`）并重启；不要通过改驱动或降低帧率绕过。
同时确认没有其他进程并发打开/探测 `/dev/video*`（见 7.10）。

### 7.7 首帧可能全黑

开流后第 0 帧可能为 Y=16、UV=128 的受限范围黑帧，第 1 帧起为正常图像；
2026-12-22 四路 30 帧并发复测中第 0 帧为有效图像（统计见
[docs/VERIFICATION.md](../docs/VERIFICATION.md) 第 7 节），不能依赖首帧状态判断
出流是否正常。应用做图像统计、标定或算法输入时仍建议丢弃首帧。

### 7.8 节点被占用

`fuser /dev/video2 /dev/video3 /dev/video4 /dev/video5` 查看占用进程。停止占用
进程后再做并发取流；不要用宽泛的 `pkill -f` 误杀其他相机相关进程。

### 7.9 `/dev/video0/1` 或 `/dev/video6..17` 没有目标格式

它们不是 OG02B10 的 1600×1302 NV16 节点；采集用 `/dev/video2..5`，并以
`media-ctl -p` 确认 `vs-video2..5` 映射。

### 7.10 并发探测导致卡死 / serdes 卸载死锁 / 本地服务冲突

- **并发探测 `/dev/video*`**：取流期间不要运行 `preflight.sh`、`gst-inspect`、
  其他 `v4l2-ctl` 或任何会打开节点的扫描工具；本板曾出现四路卡死
  （`max96712 force stream off`、CIM `ipi_drop` timeout）、`v4l2-ctl` 阻塞在
  `vb2_core_dqbuf`、释放路径在 `vid_release` 的 RT mutex 卡死并触发 hung_task
  panic。先 `fuser /dev/video*` 确认空闲、确认无残留扫描进程，同一时间只跑一组
  采集；故障后重启整机再运行 `load_modules.sh`。
- **serdes 卸载死锁**：运行中 `rmmod max96717` 会在
  `i2c_unregister_device(client)` 触发 `rtmutex deadlock`；禁止运行中卸载/重载
  `max96717`/`max96712`。`load_modules.sh` 明确保留已加载的 serdes。
- **本地服务冲突**：若板上启用 `openarm-camera-v4l2.service` /
  `openarm-camera-web.service`，与 OG02B10 拓扑/`vid_v4l2` 加载冲突；取流前停止
  并禁用这两个服务（验证板已禁用）。

## 8. 兼容性

| 项目 | 值 |
|---|---|
| 平台 | D-Robotics RDK S600 MCB V0p2 |
| 内核 | `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` |
| 模块 vermagic | `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty SMP preempt_rt mod_unload aarch64` |
| 模块签名 | `sig_id: PKCS#7`；`sig_key: 43:93:63:7B:88:0A:BA:EB:F6:F5:17:51:A9:35:51:9A:09:85:4C:47` |
| 模块依赖 | `max96712`：`lpwm_sync`；`max96717`：无；`og02b10`：无 |
| DTB | `rdk-s600-mcb-v0p2.dtb`（整板 DTB），293,543 字节，SHA256 `eec0880e2eebfa366af8e467aa2eb9eda9c8fea8901dc86beb34d8fef3a7c019` |
| 相机栈 | V4L2 栈（需先卸载系统默认 HBN 栈）；每次重启后运行 `load_modules.sh` |
| 冲突 | HBN 相机栈、S600 ISX031 DTB（同一 `/boot` 路径）、其他使用 `mipi_host0` 的相机拓扑、其他平台/板卡 DTB、本地 `openarm-camera-*` 服务 |

内核、系统包、DTB 或载板/线束变化后必须重新构建并重新上板验证，不能跨版本复用
二进制。详细版本矩阵见 [docs/VERSION.md](../docs/VERSION.md)，上板证据见
[docs/VERIFICATION.md](../docs/VERIFICATION.md)。
