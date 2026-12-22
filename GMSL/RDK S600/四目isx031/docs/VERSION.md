# 版本矩阵与兼容性（RDK S600 四目 ISX031）

本交付包为**二进制驱动包**，产物与下列环境绑定。

首版发布：2026-12-22。

## 目标平台

| 项 | 值 |
|---|---|
| 硬件 | D-Robotics RDK S600 MCB V0p2 |
| 板型字符串 | `D-Robotics RDK S600 MCB V0p2`（`/proc/device-tree/model`） |
| 相机拓扑 | 1× MAX96712（I2C-0 `0x29`）+ 4× MAX96717 串行器链路 + 主串行器访问节点 `max96717_prim@40` + 4× ISX031 |
| 输出 | 4× 1920×1536 NV16（V4L2 输出格式）；每帧 5,898,240 字节 |
| 相机栈 | V4L2 栈（`v4l2_cim`/`v4l_mipicsi`/`hobot_isp_v4l2`/`pym_v4l_drv`/`gdc_v4l_drv`/`hobot_ynr_v4l2`/`vid_v4l2`） |
| 触发 | MAX96712 LPWM0 channel 0，33,333,000 ns 周期 / 10,000 ns 占空，backchannel 到 4× MAX96717 MFP8 |

## 软件版本

| 组件 | 版本 | 检查命令 |
|---|---|---|
| 系统 | Ubuntu 24.04.3 LTS | `lsb_release -a` |
| 内核 | **6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty** | `uname -r` |
| 架构 | aarch64 | `uname -m` |
| `hobot-camera` | 5.0.1-20260211202307 | `dpkg-query -W -f='${Version}\n' hobot-camera` |
| `hobot-configs` | 5.0.1-20260211203032 | 同上 |
| `hobot-multimedia` | 5.0.1-20260304184817 | 同上 |
| `hobot-multimedia-dev` | 5.0.1-20260211202030 | 同上（仅验证环境记录；驱动运行不依赖头文件） |

## 二进制产物与绑定关系

| 产物 | 绑定对象 | 不匹配的后果 |
|---|---|---|
| `driver/ko/max96712.ko` | 目标板内核 `6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty` + D-Robotics 厂商签名 | `install.sh` 拒绝；`modprobe` 报签名/格式错误 |
| `driver/ko/max96717.ko` | 同上 | 同上 |
| `driver/ko/isx031.ko` | 同上 | 同上 |
| `driver/dtb/rdk-s600-mcb-v0p2.dtb` | 板型 `D-Robotics RDK S600 MCB V0p2`，启动项 `domufdt /hobot/rdk-s600-mcb-v0p2.dtb` | 无相机节点、属性错误或整板外设行为异常 |

### 模块 vermagic 与签名

三个发布模块的元数据：

```text
vermagic: 6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty SMP preempt_rt mod_unload aarch64
sig_id:   PKCS#7
sig_key:  43:93:63:7B:88:0A:BA:EB:F6:F5:17:51:A9:35:51:9A:09:85:4C:47
depends:
  max96712: lpwm_sync
  max96717: (空)
  isx031:   (空)
```

说明：

- 三个模块来自 D-Robotics RDK S600 SDK 5.1.0 发布镜像的
  `debian/linux-image` 内核模块目录（已剥离、已签名），模块 vermagic 构建号与验证板
  运行内核 `uname -r` **相同**。模块在验证板上与系统内核树同名模块逐字节一致；
  安装到 `updates/` 后 `depmod` 优先使用 `updates/` 中的副本。
- 不要交付或替换为 SDK 构建树中未剥离/未签名的中间产物（如
  `out/build/kernel/drivers/media/i2c/*.ko`）；这些不满足发布条件。
- `install.sh --check` 和 `preflight.sh` 会检查 vermagic 前缀、`sig_id`、`sig_key`
  以及 `max96712.ko` 的 `lpwm_sync` 依赖，任一项不符即失败。

### 设备树

`driver/dtb/rdk-s600-mcb-v0p2.dtb` 为整板 DTB（293,281 字节）：

```text
SHA256  69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532
MD5     009b1a11e48d30b5f9e4979fbb197543
```

验证板 `/boot/hobot/rdk-s600-mcb-v0p2.dtb` 与
`/usr/lib/linux-image-rdk-s600/hobot/rdk-s600-mcb-v0p2.dtb` 与本包 DTB 逐字节一致。
与 S100P ISX031 包不同，S600 验证板系统镜像自带 DTB **不存在**旧 PHY 参数问题：
其 ISX031 拓扑已经配置为 `phy_speed=2500`、`lane-rate=10000`。本包仍交付整板 DTB，
用于保证目标板具备同一套拓扑并保留备份/回滚机制。

相机相关节点（I2C 控制器基址 `/soc/i2c@34840000`，即 I2C-0）：

| 节点 | 关键属性 |
|---|---|
| `max96712@29` | `phy_type=0`（DPHY）、`phy_speed=2500`、`pwdn-gpios=<&peri_port0 4>`、`poc_en-gpios=<&gpio_exp_27 0>`、`pwms=<&lpwm0 0 33333000 20000>`（LPWM0 ch0，周期 33,333,000 ns）、`pwm-names="sync"`、`soc_trig_pin=5`、`trig_src=0`、`trig_mode=1`；无 `gmsl-rate`、`init-addr` 属性 |
| `max96717_prim@40` | 主串行器访问节点：`reg=0x40`、`rx_index=0`、`is-prim-ser` 属性存在 |
| `max96717_a@41` / `b@42` / `c@43` / `d@44` | 4 路串行器：`reg=0x41..0x44`、`link-port=0..3`、`rx_index=0`；无 `gmsl-rate`、`init-addr` 属性 |
| `isx031_a@11`..`isx031_d@14` | 4 颗 ISX031：`reg=0x11..0x14`、`addr=0x1a`、`width=1920`、`height=1536`、`data_type=0x1e`、`lane_num=4`、`mfp-reset=0`、`mfp-trigger=8`、`mfp-flash=3`，VC0..3 接入 `mipi_host0`（`lane-rate=10000`、`clock-lanes=0`、`data-lanes=1..4`、`emb-en=0`） |

运行时触发配置来自驱动日志：`period=33333000ns, duty=10000ns, offset=10us`，
`trig_src=0, trig_mode=1`；即设备树中 PWM 周期为 33,333,000 ns，驱动实际下发
占空 10,000 ns。

### 模块与系统内同名文件

- `/lib/modules/<K>/updates/` 在首次安装前不存在；系统内核树
  `kernel/drivers/media/i2c/{max96712,max96717,isx031}.ko` 为系统自带副本。
- `install.sh` 安装到 `updates/`，不删除系统模块；`uninstall.sh` 删除本包安装的
  `updates/` 文件后 `modinfo -n` 回到系统内核树路径。
- 验证板安装前后 3 个模块与系统内核树文件内容相同（SHA256 一致），因此安装/回滚
  风险低；但交付包的 `updates/` 路径仍是 `modinfo -n` 的确认重点。

## 交付内容校验

```bash
sha256sum -c checksums.txt
```

关键二进制 SHA256：

```text
a70489c2e55c5cdee6b10b11ca88120d5d10700bd8a25185994e77f5156a217f  driver/ko/max96712.ko
c9783a40a7c635b1c4ea2c1aafbe407a75c5ebfbb6c42b5f8782281d606427b2  driver/ko/max96717.ko
b4558c92f6068d53d061772bb814579cf630423aa82c02f97506911d8950a2e6  driver/ko/isx031.ko
69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532  driver/dtb/rdk-s600-mcb-v0p2.dtb
```

二进制大小：`max96712.ko` 40,833 B、`max96717.ko` 26,481 B、`isx031.ko` 30,473 B。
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
isp_service（hobot-multimedia 提供）
```

## 冲突与共存

| 项目 | 说明 |
|---|---|
| 系统默认 HBN 相机栈 | 与 V4L2 栈都占用 `mipi_host0`，不能同时加载；`load_modules.sh` 负责停止 `isp_service` 并卸载 7 个 HBN 模块 |
| 系统内核树同名模块 | `kernel/drivers/media/i2c/` 下自带 `max96712.ko`、`max96717.ko`、`isx031.ko`；本包安装到 `updates/`，`depmod` 后优先使用 `updates/`，不会删除系统模块 |
| 其他相机拓扑/整板 DTB | 本包 DTB 为整板替换；与其他相机 DTB 或自定义载板 DTB 冲突，不能同时安装两套 DTB |
| 其他平台包 | RDK S100P 包、NVIDIA Jetson 包与本包不可混用 |
| `isp_service` | 单实例；由 `load_modules.sh` 默认启动（`--no-isp-service` 可跳过） |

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
