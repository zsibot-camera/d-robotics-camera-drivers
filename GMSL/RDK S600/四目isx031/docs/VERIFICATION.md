# 上板验证记录（RDK S600 四目 ISX031）

- 日期：2026-12-22（主机日期；板端 RTC 为 2026-10-17，备份目录时间戳按板端时间）
- 平台：D-Robotics RDK S600 MCB V0p2
- 系统：Ubuntu 24.04.3 LTS
- 内核：`6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty`
- 系统包：`hobot-camera 5.0.1-20260211202307`、
  `hobot-configs 5.0.1-20260211203032`、
  `hobot-multimedia 5.0.1-20260304184817`、
  `hobot-multimedia-dev 5.0.1-20260211202030`
- 相机：1× MAX96712（I2C-0 `0x29`）+ 4× MAX96717 链路（设备树另有主串行器访问
  节点 `max96717_prim@40`）+ 4× ISX031
- 触发：MAX96712 LPWM0 ch0，33,333,000 ns / 10,000 ns，backchannel 到 MFP8

本次上板工作包括：

1. 在板端已有 V4L2 相机栈运行状态下验证四路出流、格式、媒体拓扑、触发配置与
   四路帧时间戳同步；
2. 对最终交付包（含 `checksums.txt`）执行包完整性校验、只读预检、安装检查、
   安装/默认环境加载、四路 30 帧并发落盘、四路 120 帧同步复测与回滚验证；
3. 复测过程中未重启整机、未重载 serdes 或 V4L2 平台驱动，验证后恢复板端原有
   板端本地采集服务 服务。

## 1. 平台与运行态设备树

验证板只读信息：

```text
uname -m: aarch64
/proc/device-tree/model: D-Robotics RDK S600 MCB V0p2
uname -r: 6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty
/etc/os-release: Ubuntu 24.04.3 LTS (VERSION_ID=24.04)
```

运行态设备树（`/proc/device-tree/soc/i2c@34840000`，I2C-0）包含：

```text
max96712@29
max96717_prim@40
max96717_a@41
max96717_b@42
max96717_c@43
max96717_d@44
isx031_a@11
isx031_b@12
isx031_c@13
isx031_d@14
```

关键属性实测：

| 节点 | 属性与实测值 |
|---|---|
| `max96712@29` | `phy_speed=000009c4`（2500）、`trig_src=00000000`、`trig_mode=00000001`、`soc_trig_pin=00000005`、`pwms=...0000000001fc9f0800004e20`（lpwm0 ch0，period 0x01fc9f08 = 33,333,000 ns）；`pwdn-gpios=<&peri_port0 4>`、`poc_en-gpios=<&gpio_exp_27 0>`；无 `gmsl-rate`/`init-addr` |
| `max96717_prim@40` | `reg=0x40`、`rx_index=00000000`、存在 `is-prim-ser` 属性 |
| `max96717_a@41`..`d@44` | `reg=0x41..0x44`、`link-port=00000000..00000003`、`rx_index=00000000` |
| `isx031_a@11`..`d@14` | `reg=0x11..0x14`、`addr=0000001a`、`width=00000780`（1920）、`height=00000600`（1536）、`data_type=0000001e`、`lane_num=00000004`、`mfp-reset=00000000`、`mfp-trigger=00000008`、`mfp-flash=00000003` |
| `mipi_host@0x37420000` ports 0..3 | `lane-rate=00002710`（10000）、`clock-lanes=0`、`data-lanes=1 2 3 4`、`vc_id=0..3`、`emb-en=0` |

`/boot/hobot/rdk-s600-mcb-v0p2.dtb`、
`/usr/lib/linux-image-rdk-s600/hobot/rdk-s600-mcb-v0p2.dtb` 与交付包
`driver/dtb/rdk-s600-mcb-v0p2.dtb` 均为 293,281 字节，SHA256 均为
`69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532`，
MD5 均为 `009b1a11e48d30b5f9e4979fbb197543`。

`/boot/extlinux/extlinux.conf` 中存在 S600 启动项：

```text
domufdt /hobot/rdk-s600-mcb-v0p2.dtb
```

S600 使用 `domufdt` 字段（不是 S100P 的 `fdt`）；预检按 `domufdt` 检查。

## 2. 驱动模块与系统模块一致性

交付包 3 个 `.ko` 来自 RDK S600 SDK 5.1.0 发布镜像 `debian/linux-image` 目录，
与板端系统内核树 `kernel/drivers/media/i2c/` 下同名模块逐字节一致：

```text
driver/ko/max96712.ko  40,833 B  SHA256 a70489c2e55c5cdee6b10b11ca88120d5d10700bd8a25185994e77f5156a217f
driver/ko/max96717.ko  26,481 B  SHA256 c9783a40a7c635b1c4ea2c1aafbe407a75c5ebfbb6c42b5f8782281d606427b2
driver/ko/isx031.ko    30,473 B  SHA256 b4558c92f6068d53d061772bb814579cf630423aa82c02f97506911d8950a2e6
```

元数据检查（板端 `modinfo`）：

```text
vermagic: 6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty SMP preempt_rt mod_unload aarch64
sig_id:   PKCS#7
sig_key:  43:93:63:7B:88:0A:BA:EB:F6:F5:17:51:A9:35:51:9A:09:85:4C:47
depends:
  max96712: lpwm_sync
  max96717: (空)
  isx031:   (空)
```

主机检查：3 个 `.ko` 无 `.debug_*` 段、无内部构建/用户路径；未使用 SDK 构建树中
未剥离/未签名的中间产物。

## 3. GMSL 链路、sensor 与媒体拓扑

首次上板探测的 dmesg 证据：

```text
isx031_probe enter
max96712 0-0029: phy_type=dphy, phy_speed=2500
max96712 0-0029: max96712 init done
max96712 0-0029: max96712 link 0x1 locked, lock time is 0ms
max96712 0-0029: max96712 link 0x2 locked, lock time is 0ms
max96712 0-0029: max96712 link 0x4 locked, lock time is 0ms
max96712 0-0029: max96712 link 0x8 locked, lock time is 0ms
isx031_probe end, width=1920, height=1536, data_type=0x1e, mfp_flash=3, mfp_reset=0, mfp_trigger=8
get_sensor_node_by_vcid: find sensor_node=isx031_a@11 vc=0
get_sensor_node_by_vcid: find sensor_node=isx031_b@12 vc=1
get_sensor_node_by_vcid: find sensor_node=isx031_c@13 vc=2
get_sensor_node_by_vcid: find sensor_node=isx031_d@14 vc=3
vs-video vs-video.0: init_subdev_list: done subdev_count=23 sensor_count=4
v4l-csi 37420000.mipi_host: Successfully found sensor entity, name=isx031 0-0011, vc=0
v4l-csi 37420000.mipi_host: Successfully found sensor entity, name=isx031 0-0012, vc=1
v4l-csi 37420000.mipi_host: Successfully found sensor entity, name=isx031 0-0013, vc=2
v4l-csi 37420000.mipi_host: Successfully found sensor entity, name=isx031 0-0014, vc=3
```

串行器运行态：

```text
max96717_set_pipe datatype=0x1e, 4lane, pipeZ, sensor_vc0
max96717 0-0041: max96717_set_pipe ...
max96717 0-0042: max96717_set_pipe ...
max96717 0-0043: max96717_set_pipe ...
max96717 0-0044: max96717_set_pipe ...
```

`/sys/bus/i2c/devices/0-0011..0-0014` 绑定到 `isx031`，
`0-0040..0-0044` 绑定到 `max96717`（其中 `0-0040` 为 `max96717_prim@40`
主串行器访问节点）。

`media-ctl -p -d /dev/media0` 实测拓扑：

```text
isx031 0-0011 -> mipi_host0-0 -> cim0-0 -> vs-video2 (/dev/video2)
isx031 0-0012 -> mipi_host0-1 -> cim0-1 -> vs-video3 (/dev/video3)
isx031 0-0013 -> mipi_host0-2 -> cim0-2 -> vs-video4 (/dev/video4)
isx031 0-0014 -> mipi_host0-3 -> cim0-3 -> vs-video5 (/dev/video5)
```

平台设备 `37420000.mipi_host` 与 `37620000.mipi_host` 绑定 `v4l-csi`。
`/dev/video0/1` 和 `/dev/video6..17` 存在，但只有 `/dev/video2..5` 匹配
1920×1536 NV16。

四路格式（`v4l2-ctl --get-fmt-video`）：

```text
Width/Height      : 1920/1536
Pixel Format      : 'NV16' (Y/UV 4:2:2)
Bytes per Line    : 1920
Size Image        : 5898240
```

每帧 1920×1536×2 = 5,898,240 字节；30 帧 = 176,947,200 字节。

## 4. FSYNC 触发与四路同步测量

触发/backchannel 配置 dmesg（取流期间）：

```text
max96717 0-0041..0-0044: max96717_mfp_cfg gpio_index:8, gpio_id:1, GPIO_RX_GMSL mode
max96712 0-0029: max96712_mfp_cfg tx_mode port:0..3, gpio_index:5,gpio_id:1
max96712 0-0029: max96712_trigger_cfg set lpwm sync period=33333000ns, duty=10000ns, calculate offset=10us
max96712 0-0029: max96712_trigger_cfg set lpwm trig_src=0, trig_mode=1
max96712 0-0029: max96712_trigger_cfg period(33333000ns) and duty(10000ns) has configed
max96712 0-0029: max96712 force stream on
mipi_host0-0..3 call isx031 0-0011..0-0014 s_stream, enable=1
```

四路同步测量方法：4 个并发 `v4l2-ctl --verbose --stream-count=120` 进程，
取四路 EOF 单调时钟时间戳并按 `seq` 对齐。首次上板一次测量结果：

| 指标 | 首次测量值 |
|---|---|
| 每帧四路时间戳最大-最小差值 | 最小 0.875 ms / 平均 0.889 ms / 最大 0.905 ms |
| 相对 `/dev/video2` 平均偏移 | `/dev/video3` +0.262 ms；`/dev/video4` -0.113 ms；`/dev/video5` -0.627 ms |
| 相对偏移标准差（约 4 秒） | 4–6 µs |
| 帧间隔 | 33.334 ms（约 30 fps） |

**交付复检同步复测（2026-12-22，未重启整机、多次启停流并测试默认 `load_modules.sh`
启动/停止 `isp_service` 之后）**：同一组节点、同一命令重复 5 轮，结果如下：

| 轮次 | 四路同帧最大-最小差值（最小/平均/最大） | 相对 `/dev/video2` 平均偏移 ms（video3 / video4 / video5） | 偏移标准差 µs（video3 / video4 / video5） |
|---|---|---|---|
| 1 | 5.936 / 5.949 / 5.956 ms | +4.263 / -0.413 / -1.685 | 2.78 / 2.46 / 2.76 |
| 2 | 5.986 / 5.994 / 6.006 ms | +4.292 / -0.426 / -1.702 | 3.14 / 1.71 / 2.71 |
| 3（静置 5 s 后） | 6.228 / 6.241 / 6.249 ms | +4.441 / -0.497 / -1.800 | 3.97 / 2.18 / 2.18 |
| 4（按 50 ms 错峰启动） | 32.017 / 32.026 / 32.036 ms | +4.472 / -0.512 / +31.514（对 33.334 ms 取模约 -1.820） | 2.50 / 2.42 / 2.66 |
| 5（再次启停本地服务后） | 6.508 / 6.520 / 6.527 ms | +4.610 / -0.582 / -1.911 | 3.72 / 2.88 / 2.56 |

各轮帧间隔均为 33.334 ms；同一轮内相对偏移的标准差为 2–4 µs，但跨通道存在
约 6 ms 量级的固定相位差（stagger 轮中 video5 落后约 1 个完整帧，即 31.514 ms）。
50 ms 错峰启动没有把 video3/video4 相对 video2 的相位按启动顺序移动。该结果与
首次测量 0.875–0.905 ms 不一致，本轮未重启条件下 5 次复测均未复现小于 1 ms 的
跨通道差值；触发配置日志在取流时仍显示上述 LPWM/MFP8 配置。

结论：驱动与设备树触发链路配置正确，四路可稳定同时出流、帧间隔准确；但
**不能把 0.875–0.905 ms 作为 S600 四路同步保证值**。同步相位在重启前后的可重复性
尚未确认，需在获准冷重启后按同一方法复测并确定相位差来源，再给出正式的同步指标。
此外四路 GStreamer 并发采集 60 帧，四个进程退出码均为 0；板端本地采集页面四个
通道均在线并显示实际图像（该平台当时使用本地服务管理采集进程，不属于本驱动包
内容）。

## 5. 交付包验证（2026-12-22）

验证环境：板端由本地 板端本地采集服务 占用 `/dev/video2..5`，V4L2 栈
已加载（HBN 0 个、`mops=ion`、isx031 subdev 4/4、`isp_service` 未运行）。全程未
重启整机、未重载 serdes 或 V4L2 平台驱动；涉及节点占用的取流测试前先正常停止
板端本地采集服务，测试后恢复该服务。

### 5.1 包校验与只读预检

将最终包解压至板端 `/tmp` 独立目录后执行：

```text
sha256sum -c checksums.txt        -> 13 个文件全部 OK，RC=0
./preflight.sh                    -> RC=0，0 FAIL / 5 WARN
./driver/install.sh --check       -> RC=0，平台/文件/签名/依赖检查通过
```

5 条 WARN 为：3 个 `updates/` 模块尚未安装、`isp_service` 未运行、视频节点被本地
本地采集进程占用；其余平台、内核、系统包、模块签名/vermagic、依赖、
DTB/运行态设备树、`domufdt`、HBN 0、V4L2 模块、subdev 4/4、`mops=ion`、
4 个 NV16 节点均 PASS。

### 5.2 安装、默认加载与回滚循环

```text
./driver/install.sh                         -> RC=0
./driver/load_modules.sh --no-isp-service   -> RC=0
./driver/load_modules.sh                    -> RC=0（默认路径，启动 isp_service）
./driver/uninstall.sh                       -> RC=0
```

- `install.sh` 输出板型匹配、内核匹配、模块签名/vermagic 通过；创建
  `driver/backup/pre-install/` 与 `driver/backup/20261017_180515/`（板端 RTC）；
  安装前 `updates/` 不存在，首次快照包含原 `/boot/hobot/rdk-s600-mcb-v0p2.dtb`；
  安装 3 个 `.ko` 到 `/lib/modules/<K>/updates/`、DTB 到
  `/boot/hobot/rdk-s600-mcb-v0p2.dtb` 并 `depmod -a`。`modinfo -n` 均指向
  `updates/`，安装后模块 SHA256 与包内一致；打印系统内核树同名模块的 3 条预期
  WARN；DTB SHA256 仍为 `69038e39...`。
- 就绪态执行 `load_modules.sh --no-isp-service`：输出
  `V4L2 相机栈已就绪，HBN 未加载，跳过切换`，未重载模块；摘要显示 HBN 0、
  `mops: ion`、`isx031 subdev: 4/4 已绑定`、`isp_service: 未运行`（按参数跳过）。
- 就绪态执行默认 `load_modules.sh`（不带参数）：同样跳过模块切换，并启动
  `isp_service`（实测 PID 28391，摘要 `isp_service: 运行中`）；在 `isp_service`
  运行状态下四路并发各采集 5 帧成功（4 个进程退出码均为 0）。随后按精确 PID
  停止 `isp_service`，确认其已退出。
- 停止 板端本地采集服务 后做四路并发 30 帧落盘：4 个文件均为
  176,947,200 字节，MD5 分别为
  `video2 99a6819006f2d9f5bfdff640c5609c81`、
  `video3 f3335cc6f1cec3c389867e4b73be7724`、
  `video4 21a676a8c1cc49cad932ccd72d82c825`、
  `video5 b0ba96d874b8d2751b372ada160b827c`，四路互不相同。
- 首帧复核：本次 4 路第 0 帧均不是黑帧（Y 最小值 6–11、最大值 255、
  均值 110.3–112.6；UV 均值 128.6–129.0，与第 1 帧统计一致）。文档中“开流第 0 帧
  可能为黑帧”保留为保守建议，但本次 S600 复测未复现全黑首帧。
- 同步复测见第 4 节：跨通道相位差 5.95–6.52 ms（stagger 轮 32.0 ms），与首次
  0.875–0.905 ms 不一致。
- 取流启停期间 dmesg 出现少量 `cim0 ... request buffer fail` /
  `drop old next_buf`，以及 stream off 时 `max96712_trigger_enable port1 need use
  pwm, don't disable pwm` / `max96712 force stream off` 日志；未出现持续停帧。
- `uninstall.sh` 使用 `backup/pre-install/`：删除 `updates/` 下安装前不存在的
  3 个模块，恢复 `/boot/hobot/rdk-s600-mcb-v0p2.dtb`，执行 `depmod -a`；
  `updates/` 目录被移除，`modinfo -n` 回到系统内核树路径；DTB SHA256 仍为
  `69038e39...`。回滚后 `preflight.sh` 为 RC=0、0 FAIL / 4 WARN（3 个 updates
  未安装、`isp_service` 未运行；节点已释放）。
- 板端 `/tmp` 临时验证目录、采集文件和日志已清理；恢复
  板端本地采集服务（active），`/api/status` 四路在线且帧计数递增；
  最终板端 `isp_service` 未运行、`updates/` 不存在、DTB SHA256 未变。

## 6. 未覆盖项与限制

1. **未执行重启及 HBN → V4L2 冷启动切换**：验证板当时由本地开机服务直接加载
   V4L2 栈，本次未获授权重启整机，因此“重启后由系统默认 HBN 栈切换到 V4L2 栈”
   路径和 `uninstall.sh` + 重启恢复 HBN 默认栈路径未在本次交付复检中实测。脚本
   逻辑沿用 S100P 包已在实机验证的流程，但 S600 上仍需在允许重启时补测。
2. **同步相位复测与初测不一致**：同一块验证板在不重启条件下多次启停流后，
   四路跨通道相位差为 5.95–6.52 ms，未复现首次 0.875–0.905 ms；需在冷重启后
   用同一测量方法复测，确认同步指标和 phase 是否随启动/触发状态漂移，现场若要求
   严格多目同步应追加硬件同步验证，不能仅依据本记录宣称 <1 ms。
3. **未执行 30 分钟稳定性 soak**，未记录 RSS/fd/温度长时间变化。
4. **未覆盖多板/多模组/不同线束的一致性**：30 帧落盘和同步测量均在单一验证板、
   单套四目模组上完成；不同载板、线束、接插件或模组个体差异未覆盖。
5. 板端日志曾出现 `cim0 ipi* ... timeout` / `ipi_drop`，以及反复启停流窗口的
   `request buffer fail` / `drop old next_buf`；已有四路并发采集和落盘成功，不能
   据此宣称所有开关流时序下零 `ipi_drop`。若现场持续出现，应先检查节点占用、
   供电/线束和触发配置。
6. **默认 `isp_service` 在重启后的首次启动流程未覆盖**：本次只验证了就绪态下
   默认 `load_modules.sh` 能启动 `isp_service` 且四路可取流；重启后 HBN→V4L2
   冷切换路径仍需按第 1 项补测。

## 7. 发布二进制与交付包校验范围

上板验证使用的模块/DTB 与交付文件 SHA256 一致（见
[docs/VERSION.md](VERSION.md)）。主机检查结果：

- 三个 `.ko` 无 `.debug_*` 段；
- `strings` 未发现主机用户目录或构建机绝对路径；
- `modinfo` 显示 vermagic 构建号与运行内核一致、`sig_id: PKCS#7`、`sig_key` 为
  D-Robotics 厂商密钥；`max96712.ko` 依赖 `lpwm_sync`；
- 包内无源码、内部头文件、测试、构建脚本、调试符号、客户数据、板端密码或本机路径；
- 交付包仅含 `README.md`、`driver/README.md`、`docs/VERSION.md`、
  `docs/VERIFICATION.md`、`checksums.txt`、`.gitignore`、4 个脚本、3 个 `.ko` 和
  1 个 `.dtb`；
- `checksums.txt` 覆盖除自身外所有文件（含 `.gitignore`），主机与板端
  `sha256sum -c` 均通过；4 个脚本通过 `bash -n` 语法检查。

板上只读复检可在包目录执行：

```sh
sha256sum -c checksums.txt
./preflight.sh
sudo ./driver/install.sh --check
```
