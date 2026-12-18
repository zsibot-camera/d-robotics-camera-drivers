# 版本矩阵与兼容性

本交付包为**二进制驱动包**，产物与下列环境绑定。

首版发布：2026-12-18。

## 目标平台

| 项 | 值 |
|---|---|
| 硬件 | D-Robotics RDK S100P V1P0 |
| 板型字符串 | `D-Robotics RDK S100P V1P0`（`/proc/device-tree/model`） |
| 相机拓扑 | 1× MAX96712（I2C-3 `0x29`）+ 4× MAX96717 + 4× ISX031 |
| 输出 | 4× 1920×1536 NV16（V4L2 输出格式）；每帧 5,898,240 字节 |
| 相机栈 | V4L2 栈（`v4l2_cim`/`v4l_mipicsi`/`hobot_isp_v4l2`/`pym_v4l_drv`/`gdc_v4l_drv`/`hobot_ynr_v4l2`/`vid_v4l2`） |
| 触发 | MAX96712 LPWM0 channel 2，33,333,000 ns 周期 / 10,000 ns 占空，backchannel 到 4× MAX96717 MFP8 |

## 软件版本

| 组件 | 版本 | 检查命令 |
|---|---|---|
| 系统 | Ubuntu 22.04.5 LTS | `lsb_release -a` |
| 内核 | **6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty** | `uname -r` |
| 架构 | aarch64 | `uname -m` |
| `hobot-camera` | 4.0.5-20260226134124 | `dpkg-query -W -f='${Version}\n' hobot-camera` |
| `hobot-configs` | 4.0.5-20260211104956 | 同上 |
| `hobot-multimedia` | 4.0.5-20260211103855 | 同上 |
| `hobot-multimedia-dev` | 4.0.5-20260317191728 | 同上（仅验证环境记录；驱动运行不依赖头文件） |

## 二进制产物与绑定关系

| 产物 | 绑定对象 | 不匹配的后果 |
|---|---|---|
| `driver/ko/max96712.ko` | 目标板内核 `6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty` + D-Robotics 厂商签名 | `install.sh` 拒绝；`modprobe` 报签名/格式错误 |
| `driver/ko/max96717.ko` | 同上 | 同上 |
| `driver/ko/isx031.ko` | 同上 | 同上 |
| `driver/dtb/rdk-s100p-v1p0.dtb` | 板型 `D-Robotics RDK S100P V1P0`，启动项 `fdt /hobot/rdk-s100p-v1p0.dtb` | 无相机节点、PHY 参数错误或整板外设行为异常 |

### 模块 vermagic 与签名（重要）

三个发布模块的元数据：

```text
vermagic: 6.1.158-rt58-DR-4.0.5-2610141148-g303a38-dirty-g1a67dd-dirty SMP preempt_rt mod_unload aarch64
sig_id:   PKCS#7
sig_key:  43:93:63:7B:88:0A:BA:EB:F6:F5:17:51:A9:35:51:9A:09:85:4C:47
depends:
  max96712: lpwm_sync
  max96717: (空)
  isx031:   (空)
```

说明：

- 模组构建于 D-Robotics S100P SDK 4.0.5 源码树，构建号
  `6.1.158-rt58-DR-4.0.5-2610141148-g303a38-dirty-g1a67dd-dirty` 与板端运行内核
  构建号 `6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty` 不同。
  D-Robotics 内核在 `check_modinfo()` 中关闭了 vermagic 不匹配拒绝，同时板端内核
  启用 `CONFIG_MODULE_SIG_FORCE=y`，依靠 D-Robotics 厂商 PKCS#7 签名放行，因此
  本包在验证板上实测可加载运行。
- 该行为依赖 D-Robotics 内核的定制逻辑，**不是通用兼容性保证**；不要在其他内核、
  其他系统包版本或未签名模块上套用。目标环境变化后必须用对应 SDK 源码树重新构建、
  签名并上板验证。
- `install.sh --check` 和 `preflight.sh` 会检查 vermagic 前缀、`sig_id`、`sig_key`
  以及 `max96712.ko` 的 `lpwm_sync` 依赖，任一项不符即失败。

### 设备树

`driver/dtb/rdk-s100p-v1p0.dtb` 为整板 DTB（153,645 字节）：

```text
SHA256  22c7cb22c7bbf2e61cc39c7b9f03dad2000fe579579c77cfc623807e467b46dc
MD5     0c0a160164def20794dcb05275e05f82
```

相机相关节点（I2C 控制器基址 `/soc/i2c@39450000`，即 I2C-3）：

| 节点 | 关键属性 |
|---|---|
| `max96712@29` | `gmsl-rate=3`（3 Gbps）、`phy_type=0`（DPHY）、`phy_speed=2500`、`pwdn-gpios`、无 `poc_en-gpios`、`pwms` LPWM0 ch2 `33333000/10000 ns`、`soc_trig_pin=5`、`trig_src=0`、`trig_mode=1` |
| `max96717@40` / `@42` / `@43` / `@44` | 四个串行器，`gmsl-rate=3`、`init-addr=0x40`、`link-port=0..3`；链路 A 标 `is-prim-ser` |
| `isx031_a@34`..`isx031_d@37` | `addr=0x1a`、`width=1920`、`height=1536`、`data_type=0x1e`、`lane_num=4`、`mfp-reset=0`、`mfp-trigger=8`、`mfp-flash=3`，VC0..3 接入 `mipi_host4`（`lane-rate=10000`、`clock-lanes=0`、`data-lanes=1..4`、`emb-en=0`） |

系统镜像自带 DTB（板端 `/boot/hobot/rdk-s100p-v1p0.dtb.orig` 与
`/usr/lib/linux-image-rdk-s100/hobot/rdk-s100p-v1p0.dtb` 相同，153,446 字节，
SHA256 `c515d72f77e6802feaabb08e38f06254d01b15858f14a5a04052fba4462e26f4`，
MD5 `5293e3d327db80adeb3cf43259e1ea4a`）**已包含旧版 ISX031 节点**，不是无相机
节点的 DTB；其配置为 `phy_speed=1200`、MIPI `lane-rate=4800`，无 `gmsl-rate`/
`init-addr`，且保留 `poc_en-gpios` 与 I2C0 `pinctrl-1`。本板实测该旧配置会触发
CIM `height error vcnt1024` / `ipi_drop` / `bndry_frm_fatal`，无法正常出流。

本包 DTB 相对系统镜像 DTB 的反编译语义差异只有：

- `max96712@29`：`phy_speed` `0x4b0`（1200）→ `0x9c4`（2500）；新增 `gmsl-rate=3`；
  删除 `poc_en-gpios`；
- 4× `max96717@40/@42/@43/@44`：新增 `gmsl-rate=3` 与 `init-addr=0x40`；
- `mipi_host4` 四个 endpoint：`lane-rate` `0x12c0`（4800）→ `0x2710`（10000）；
- 禁用 I2C0（`/soc/i2c@39420000`）上的 `tpt29554a@20`、`tpt29554a@24`、
  `tpt29555a@27` 与 `hdmi-bridge@2b`；
- 删除 I2C0 的 `pinctrl-1`，`pinctrl-names` 仅保留 `"default"`（本板 I2C0 SCL
  恒低，避免启动时 I2C 超时）；
- 其余节点（含 4× ISX031 节点属性、以太网/MDIO）无实质变化；`phandle` 编号变化
  由节点属性增减引起，不是功能差异。

由于是整板 DTB，目标板若有其他自定义设备树修改，需要合并后使用 `--no-dtb`，
不要直接覆盖。

## 交付内容校验

```bash
sha256sum -c checksums.txt
```

关键二进制 SHA256：

```text
c878f629d5757c3bf84abf174b29f54c581540356d717e6a4ee0559573713712  driver/ko/max96712.ko
cc7f9aad107c1a8dfb1dbd714fd059088154d2a1cecee25b7a07da7ab2528304  driver/ko/max96717.ko
e49a201b741b93d3b7644c4ef7a440c526e623019a928e288704011942f2ddfe  driver/ko/isx031.ko
22c7cb22c7bbf2e61cc39c7b9f03dad2000fe579579c77cfc623807e467b46dc  driver/dtb/rdk-s100p-v1p0.dtb
```

二进制大小：`max96712.ko` 40,857 B、`max96717.ko` 27,521 B、`isx031.ko` 30,177 B。
三个模块均无 `.debug_*` 段、无内部构建/用户路径。

## 依赖包与工具

系统包（由板端镜像提供）：

```text
hobot-camera
hobot-configs
hobot-multimedia
```

系统模块（由上述包提供，本包不安装/不覆盖）：

```text
lpwm_sync hobot_camsys_adapter vid_v4l2 v4l_mipicsi v4l2_cim hobot_isp_v4l2
pym_v4l_drv gdc_v4l_drv hobot_ynr_v4l2 videobuf2-common videobuf2-v4l2
videobuf2-memops videobuf2-dma-contig v4l2-mem2mem
```

安装/检查脚本还依赖：

```text
kmod (modinfo/depmod/modprobe), v4l2-utils (v4l2-ctl), media-ctl, fuser
isp_service（hobot-multimedia 提供，V4L2 出流需要）
```

## 冲突与共存

| 项目 | 说明 |
|---|---|
| 系统默认 HBN 相机栈 | 与 V4L2 栈都占用 `mipi_host4`，不能同时加载；`load_modules.sh` 负责停止 `isp_service` 并卸载 7 个 HBN 模块 |
| 系统内核树同名模块 | `kernel/drivers/media/i2c/` 下自带 `max96712.ko`、`max96717.ko`、`isx031.ko`；本包安装到 `updates/`，`depmod` 后优先使用 `updates/`，不会删除系统模块 |
| 其他相机拓扑/整板 DTB | 本包 DTB 为整板替换，包含 I2C0/HDMI/POC 调整；与其他相机 DTB（包括四目 OG02B10 包 DTB）或自定义载板 DTB 冲突，不能同时安装两套 DTB |
| 其他平台包 | NVIDIA Jetson 包、RDK S600 包与本包不可混用 |
| `isp_service` | 单实例；由 `load_modules.sh` 启动（`--no-isp-service` 可跳过） |

## 升级约束

1. **不要只升级内核或 `hobot-*` 系统包而保留旧驱动**：模块签名/vermagic 绑定和
   系统相机栈 ABI 都可能变化，需要在新版本 SDK 源码树重编并重新上板验证。
2. 内核、系统包或板卡配置变化后，必须重新构建 `max96712`/`max96717`/`isx031`
   与 DTB，不能直接复用本包二进制。
3. **不要跨平台/跨板卡复用** `.ko` 或 DTB。
4. 更换线束、接插件、模组或 GMSL link 顺序时，需要按实际硬件调整设备树并重编 DTB。
5. 本包不含 SDK、深度算法、标定、ROS2；不要套用其他平台/模组的标定或深度配置。
6. V4L2 采集格式固定为 **1920×1536 NV16**；不要按其他分辨率或 YUYV 配置采集端。
7. 每次重启后都需要运行 `driver/load_modules.sh` 切换到 V4L2 栈；默认启动的
   `hobot-loadko.service` 会加载 HBN 栈。
8. 不要在运行中卸载/重载 V4L2 平台驱动；不要在运行中手工重载 serdes 驱动或做
   sysfs bind/unbind。
9. 不要用未剥离、带调试符号或内部路径的构建产物替换发布包。
10. DTB 为整板 DTB；目标板有其他设备树定制时先合并，不要直接覆盖。

## 相关文档

- [包根 README](../README.md)
- [驱动安装说明](../driver/README.md)
- [上板验证记录](VERIFICATION.md)
