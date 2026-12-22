# 上板验证记录（RDK S600 四目 OG02B10）

- 日期：2026-12-22（主机日期；板端 RTC 为 2026-10-17，备份目录与日志时间戳按板端时间）
- 平台：D-Robotics RDK S600 MCB V0p2
- 系统：Ubuntu 24.04.3 LTS
- 内核：`6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty`
- 系统包：`hobot-camera 5.0.1-20260211202307`、
  `hobot-configs 5.0.1-20260211203032`、
  `hobot-multimedia 5.0.1-20260304184817`、
  `hobot-multimedia-dev 5.0.1-20260211202030`
- 相机：1× MAX96712（I2C-0 `0x29`）+ 4× MAX96717 链路（`max96717_a..d@43..46`，
  设备树另有主串行器访问节点 `max96717_prim@42`，均 `init-addr=0x42`）+ 4× OG02B10
  （`og02b10_a..d@11..14`，I2C 地址 `0x20`）
- 触发：MAX96712 LPWM0 ch0，33,333,000 ns / 10,000 ns，backchannel 到 MFP7

本次上板工作包括：

1. 安装 OG02B10 整板 DTB 与 3 个内核模块，重启后从系统默认 HBN 栈切换到 V4L2 栈，
   验证四路链路、格式、媒体拓扑与触发配置；
2. 四路并发 30 帧落盘、首帧统计、四路 120 帧时间戳同步测量（3 轮）与 30 分钟四路
   并发连续取流稳定性测试；
3. 对最终交付包执行包完整性校验、只读预检、安装检查、就绪态加载（含
   `--no-isp-service` 与默认启动 `isp_service`）、回滚验证；
4. 记录验证过程中发生的并发探测卡死/内核 panic、运行中卸载 serdes 死锁等限制，
   后续复测全程避免重载 serdes 或 V4L2 平台驱动。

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
max96717_prim@42
max96717_a@43
max96717_b@44
max96717_c@45
max96717_d@46
og02b10_a@11
og02b10_b@12
og02b10_c@13
og02b10_d@14
```

关键属性实测：

| 节点 | 属性与实测值 |
|---|---|
| `max96712@29` | `phy_type=00000000`（DPHY）、`phy_speed=000009c4`（2500）、`trig_src=00000000`、`trig_mode=00000001`、`soc_trig_pin=00000005`、`pwms=...0000000001fc9f0800004e20`（lpwm0 ch0，period 0x01fc9f08 = 33,333,000 ns）；`pwdn-gpios=<&peri_port0 4>`、`poc_en-gpios=<&gpio_exp_27 0>`；无 `gmsl-rate`/`init-addr` |
| `max96717_prim@42` | `reg=0x42`、`init-addr=00000042`、`rx_index=00000000`、存在 `is-prim-ser` 属性 |
| `max96717_a@43`..`d@46` | `reg=0x43..0x46`、`init-addr=00000042`、`link-port=00000000..00000003`、`rx_index=00000000` |
| `og02b10_a@11`..`d@14` | `reg=0x11..0x14`、`addr=00000020`（0x20）、`width=00000640`（1600）、`height=00000515`（1301）、`data_type=0000001e`、`lane_num=00000002`、`mfp-reset=00000005`、`mfp-trigger=00000007`、`mfp-flash=ffffffff` |
| `mipi_host@0x37420000` ports 0..3 | `lane-rate=00002710`（10000）、`clock-lanes=0`、`data-lanes=1 2 3 4`、`vc_id=0..3`、`emb-en=0` |
| `mipi_host@0x37620000` | `status=disabled` |
| `/soc/i2c@34841000`（I2C-1） | 10 个同名相机节点 `status=disabled` |

DTB 文件实测：

```text
/boot/hobot/rdk-s600-mcb-v0p2.dtb（安装本包后）
  293,543 B  SHA256 eec0880e2eebfa366af8e467aa2eb9eda9c8fea8901dc86beb34d8fef3a7c019
             MD5    858386505025ea2a50c33e70d69d07a1
/usr/lib/linux-image-rdk-s600/hobot/rdk-s600-mcb-v0p2.dtb（系统镜像自带，ISX031 拓扑）
  293,281 B  SHA256 69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532
             MD5    009b1a11e48d30b5f9e4979fbb197543
板端验证暂存目录中的同名交付副本
  293,543 B  SHA256 eec0880e2eebfa366af8e467aa2eb9eda9c8fea8901dc86beb34d8fef3a7c019
```

安装前备份 `driver/backup/{pre-install,20261017_182818,20261017_185801}/` 中保存的
均为原始系统镜像 ISX031 DTB（293,281 B，SHA256 `69038e39...`）。

`/boot/extlinux/extlinux.conf` 中存在 S600 启动项：

```text
domufdt /hobot/rdk-s600-mcb-v0p2.dtb
```

S600 使用 `domufdt` 字段（不是 S100P 的 `fdt`）；预检按 `domufdt` 检查。

## 2. 驱动模块与系统模块一致性

交付包 3 个 `.ko`：

```text
driver/ko/max96712.ko  40,833 B  SHA256 a70489c2e55c5cdee6b10b11ca88120d5d10700bd8a25185994e77f5156a217f
driver/ko/max96717.ko  26,481 B  SHA256 c9783a40a7c635b1c4ea2c1aafbe407a75c5ebfbb6c42b5f8782281d606427b2
driver/ko/og02b10.ko   30,713 B  SHA256 3c1c5de892d1be440776ef93e85d704590d809b25ea72bd8eb5e931dc3343d6c
```

来源与板端比对：

- `max96712.ko`、`max96717.ko` 来自 RDK S600 SDK 5.1.0 发布镜像
  `debian/linux-image` 目录，与板端系统内核树
  `/lib/modules/<K>/kernel/drivers/media/i2c/{max96712,max96717}.ko` 逐字节一致
  （SHA256 分别为 `a70489c2...`、`c9783a40...`）。
- `og02b10.ko` 使用匹配的 RDK S600 SDK 5.1.0 内核源码树构建，经
  `aarch64-none-linux-gnu-strip --strip-debug` 处理后带厂商签名；系统内核树没有
  `og02b10.ko`（`find /lib/modules/<K> -name og02b10.ko*` 仅命中 `updates/`）。
- 系统内核树还包含 `isx031.ko`（30,473 B，SHA256 `b4558c92...`），本包未改动。

元数据检查（板端 `modinfo`）：

```text
vermagic: 6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty SMP preempt_rt mod_unload aarch64
sig_id:   PKCS#7
sig_key:  43:93:63:7B:88:0A:BA:EB:F6:F5:17:51:A9:35:51:9A:09:85:4C:47
depends:
  max96712: lpwm_sync
  max96717: (空)
  og02b10:  (空)
```

主机检查：3 个 `.ko` 无 `.debug_*` 段、无内部构建/用户路径；未使用 SDK 构建树中
未剥离/未签名的中间产物。

## 3. GMSL 链路、sensor 与媒体拓扑

干净启动后（HBN 默认栈启动，随后 `load_modules.sh` 切换）的 dmesg 探测证据：

```text
max96712 0-0029: phy_type=dphy, phy_speed=2500
max96712 0-0029: max96712 init done
max96712 0-0029: max96712 link 0x1 locked, lock time is 0ms
max96717 0-0043: max96717_set_pipe datatype=0x1e, 2lane, pipeZ, sensor_vc0
og02b10_probe end, width=1600, height=1301, data_type=0x1e, mfp_flash=-1, mfp_reset=5, mfp_trigger=7
max96712 0-0029: max96712 link 0x2 locked, lock time is 0ms
og02b10_probe end, width=1600, height=1301, data_type=0x1e, mfp_flash=-1, mfp_reset=5, mfp_trigger=7
max96712 0-0029: max96712 link 0x4 locked, lock time is 0ms
og02b10_probe end, width=1600, height=1301, data_type=0x1e, mfp_flash=-1, mfp_reset=5, mfp_trigger=7
max96712 0-0029: max96712 link 0x8 locked, lock time is 0ms
og02b10_probe end, width=1600, height=1301, data_type=0x1e, mfp_flash=-1, mfp_reset=5, mfp_trigger=7
get_sensor_node_by_vcid: find sensor_node=og02b10_a@11 vc=0
vs-video vs-video.0: init_subdev_list: add sensor node=og02b10_a@11 vc=0 i2c=0-0011
get_sensor_node_by_vcid: find sensor_node=og02b10_b@12 vc=1
vs-video vs-video.0: init_subdev_list: add sensor node=og02b10_b@12 vc=1 i2c=0-0012
get_sensor_node_by_vcid: find sensor_node=og02b10_c@13 vc=2
vs-video vs-video.0: init_subdev_list: add sensor node=og02b10_c@13 vc=2 i2c=0-0013
get_sensor_node_by_vcid: find sensor_node=og02b10_d@14 vc=3
vs-video vs-video.0: init_subdev_list: add sensor node=og02b10_d@14 vc=3 i2c=0-0014
vs-video vs-video.0: init_subdev_list: done subdev_count=22 sensor_count=4
v4l-csi 37420000.mipi_host: Successfully found sensor entity, name=og02b10 0-0011, vc=0
v4l-csi 37420000.mipi_host: Successfully found sensor entity, name=og02b10 0-0012, vc=1
v4l-csi 37420000.mipi_host: Successfully found sensor entity, name=og02b10 0-0013, vc=2
v4l-csi 37420000.mipi_host: Successfully found sensor entity, name=og02b10 0-0014, vc=3
```

运行态 I2C 绑定：

```text
0-0029 -> max96712
0-0042 -> max96717（max96717_prim@42，主串行器访问节点）
0-0043 -> max96717（max96717_a@43）
0-0044 -> max96717（max96717_b@44）
0-0045 -> max96717（max96717_c@45）
0-0046 -> max96717（max96717_d@46）
0-0011 -> og02b10
0-0012 -> og02b10
0-0013 -> og02b10
0-0014 -> og02b10
37420000.mipi_host -> v4l-csi
```

`media-ctl -p -d /dev/media0` 实测拓扑：

```text
og02b10 0-0011 -> mipi_host0-0 -> cim0-0 -> vs-video2 (/dev/video2)
og02b10 0-0012 -> mipi_host0-1 -> cim0-1 -> vs-video3 (/dev/video3)
og02b10 0-0013 -> mipi_host0-2 -> cim0-2 -> vs-video4 (/dev/video4)
og02b10 0-0014 -> mipi_host0-3 -> cim0-3 -> vs-video5 (/dev/video5)
```

GMSL link 与串行器/视频节点对应关系：

```text
link 0x1 -> max96717 0-0043 -> og02b10 0-0011 (vc=0) -> /dev/video2
link 0x2 -> max96717 0-0044 -> og02b10 0-0012 (vc=1) -> /dev/video3
link 0x4 -> max96717 0-0045 -> og02b10 0-0013 (vc=2) -> /dev/video4
link 0x8 -> max96717 0-0046 -> og02b10 0-0014 (vc=3) -> /dev/video5
```

四路格式（`v4l2-ctl --get-fmt-video`）：

```text
Width/Height      : 1600/1302
Pixel Format      : 'NV16' (Y/UV 4:2:2)
Bytes per Line    : 1600
Size Image        : 4166400
```

每帧 1600×1302×2 = 4,166,400 字节；30 帧 = 124,992,000 字节。
`/dev/video0/1` 和 `/dev/video6..17` 存在，但只有 `/dev/video2..5` 匹配
1600×1302 NV16。

## 4. FSYNC 触发与四路同步测量

触发/backchannel 配置 dmesg（取流期间）：

```text
max96717 0-0044: max96717_mfp_cfg gpio_index:7, gpio_id:1, GPIO_RX_GMSL mode
max96717 0-0045: max96717_mfp_cfg gpio_index:7, gpio_id:1, GPIO_RX_GMSL mode
max96717 0-0043: max96717_mfp_cfg gpio_index:7, gpio_id:1, GPIO_RX_GMSL mode
max96717 0-0046: max96717_mfp_cfg gpio_index:7, gpio_id:1, GPIO_RX_GMSL mode
max96712 0-0029: max96712_mfp_cfg tx_mode port:1, gpio_index:5,gpio_id:1
max96712 0-0029: max96712_trigger_cfg set lpwm sync period=33333000ns, duty=10000ns, calculate offset=10us
max96712 0-0029: max96712_trigger_cfg set lpwm trig_src=0, trig_mode=1
max96712 0-0029: max96712_mfp_cfg tx_mode port:2, gpio_index:5,gpio_id:1
max96712 0-0029: max96712_mfp_cfg tx_mode port:0, gpio_index:5,gpio_id:1
max96712 0-0029: max96712_mfp_cfg tx_mode port:3, gpio_index:5,gpio_id:1
max96712 0-0029: max96712_trigger_cfg period(33333000ns) and duty(10000ns) has configed
max96712 0-0029: max96712 force stream on
mipi_host0-3 call og02b10 0-0014 s_stream, enable=1
mipi_host0-1 call og02b10 0-0012 s_stream, enable=1
mipi_host0-2 call og02b10 0-0013 s_stream, enable=1
mipi_host0-0 call og02b10 0-0011 s_stream, enable=1
```

四路同步测量方法：独立四路并发采集程序同时打开 `/dev/video2..5`，配置
1600×1302 NV16 / MMAP，读取每帧 `VIDIOC_DQBUF` 返回的 V4L2 缓冲区时间戳并按
`seq` 对齐（丢弃各通道前 10 帧启动阶段），每轮各 120 帧，连续 3 轮；另用 4 个
并发 `v4l2-ctl --verbose --stream-count=120 --stream-to=/dev/null` 独立交叉验证一轮。
时间戳均为 `ts-monotonic, ts-src-eof`。

四路共同可用帧与帧率（capture4，3 轮）：

| 轮次 | 每路帧数 | 共同 `seq`（`seq>=10`） | 单路时间跨度（s） | 平均 fps |
|---|---|---|---|---|
| 1 | 120 | 120（110） | 3.971978–3.971997 | 29.9597–29.9599 |
| 2 | 120 | 120（110） | 3.971981–3.971999 | 29.9597–29.9599 |
| 3 | 120 | 120（110） | 3.971970–3.971990 | 29.9597–29.9599 |

按 `seq` 对齐后的结果（偏移均相对 `video5`，模帧相位为对 33.378 ms 帧周期取模后的
等效相位）：

| 测量 | video2 相位（ms） | video3 相位（ms） | video4 相位（ms） | video5 相位（ms） | 模帧相位跨度（ms） | 同 `seq` 原始最大最小差（ms） |
|---|---|---|---|---|---|---|
| capture4 第 1 轮 | -2.527 | -7.294 | -4.229 | 0 | 7.294 | 69.275–69.289 |
| capture4 第 2 轮 | -2.537 | -7.310 | -4.237 | 0 | 7.310 | 69.286–69.300 |
| capture4 第 3 轮 | -2.546 | -7.329 | -4.248 | 0 | 7.329 | 35.917–35.932 |
| `v4l2-ctl` 独立交叉验证 | -2.667 | -7.545 | -4.366 | 0 | 7.545 | 30.702–30.721 |

- 同 `seq` 原始最大最小差（35.9–69.3 ms）包含整数个帧周期偏移，**不能直接当作
  四路硬件同步误差**。例如第 1 轮 `video2` 相对 `video5` 平均 -69.283 ms ≈
  2 帧（2×33.378 ms）再加 -2.527 ms 模帧相位；第 3 轮 `video2` 平均 -35.924 ms
  ≈ 1 帧再加 -2.546 ms。模帧相位在 3 轮内稳定（轮间漂移 ≤0.035 ms），轮内抖动
  （样本总体标准差）为 0.0023–0.0062 ms（capture4）和 0.0024–0.0040 ms
  （`v4l2-ctl`）。
- 独立 `v4l2-ctl` 交叉验证与 capture4 的模帧相位差 ≤0.22 ms，四路相位跨度
  7.29–7.55 ms；`v4l2-ctl` 记录的首帧时间戳依次为 2039.887679 / 2039.882808 /
  2039.885981 / 2039.856965 s（`video2..5`），末帧为 2043.859670 / 2043.854792 /
  2043.857971 / 2043.828961 s。
- 结论：四路均稳定锁定在约 30 Hz 的同一触发周期上，帧间隔稳定；`VIDIOC_DQBUF`
  的 EOF 时间戳存在确定性的通道间相位差，模帧相位跨度约 7.3–7.5 ms。该指标不能
  证明四路曝光严格同时，也不能宣称亚毫秒级硬件同步保证。早先一次未清理并发扫描
  进程之前的单次测量曾得到 0.616 ms 相位差（均值 0.616 ms / 最大 0.624 ms），
  在干净重启后的复测中**未复现**，本记录不将其作为结论或保证值。若应用要求严格
  同步，应追加示波器/GPIO/曝光时序等外部硬件验证。

原始时间戳采样示例（capture4 CSV 前 4 行）：

```text
C 0 0 0 1971.763010 4166400 8193
C 1 0 0 1971.791631 4166400 8193
C 2 0 0 1971.794686 4166400 8193
C 0 1 1 1971.796385 4166400 8193
```

`v4l2-ctl` 原始时间戳行示例：

```text
cap dqbuf: 0 seq:      0 bytesused: 4166400 ts: 2039.887679 field: None (ts-monotonic, ts-src-eof)
cap dqbuf: 3 seq:    119 bytesused: 4166400 ts: 2043.859670 delta: 33.379 ms fps: 29.96 field: None (ts-monotonic, ts-src-eof)
```

## 5. 验证过程中的并发探测卡死/内核 panic 与运行限制

本次验证早期（板端 RTC 2026-10-17 19:00 前后）在四路取流期间，一个此前
`gst-inspect-1.0 v4l2src` 调用遗留的 `gst-plugin-scan` 扫描进程仍在并发打开
`/dev/video*`，导致四路全部停帧：

```text
max96712 0-0029: max96712 force stream off
cim0 ... ipi ... timeout / ipi_drop
```

当时 4 个 `v4l2-ctl` 进程阻塞在 `vb2_core_dqbuf`；并发扫描进程阻塞在
`vid_release -> vb2_fop_release -> __rt_mutex_slowlock_locked`（`vid_v4l2` 的
`vid_vb2_ops` 缺少 `.wait_prepare`/`.wait_finish`），随后在 uptime 605.167 s 由
CPU6 的 `khungtaskd` 触发 hung_task 内核 panic 并自动重启。板端 pstore/ramoops
保留了该次 panic 记录（验证时已取证）。重启后未再使用该残留扫描进程，重新运行
`load_modules.sh` 完成干净启动，本次清理后的 30 分钟 soak 和所有复测均在
**无并发探测**条件下完成。

其他运行限制（本次验证实测或确认）：

- **运行中 `rmmod max96717` 会在 `i2c_unregister_device(client)` 触发
  `rtmutex deadlock`**，进程卡死；因此 `load_modules.sh` 明确不卸载
  `max96717`/`max96712`，只复用已加载的 serdes 并在缺失时补 `modprobe`。
- 运行中卸载/重载 V4L2 平台驱动（如 `gdc_v4l_drv`）会留下平台设备 sysfs 残留，
  使后续 probe 报 `-17`（`.../regdump` 重复），只能重启恢复。
- 验证板上的本地 `openarm-camera-v4l2.service` / `openarm-camera-web.service`
  与 OG02B10 拓扑/`vid_v4l2` 加载冲突；已停止并禁用，验证期间保持
  `inactive`/`disabled`。`openarm-pico-web-chassis.service` 与相机无关，未改动。

## 6. 交付包验证（2026-12-22）

### 6.1 包校验与只读预检

`checksums.txt` 覆盖 13 个文件（包目录共 14 个文件，含 `checksums.txt` 自身）。
最终交付包在板端验证暂存目录执行：

```text
sha256sum -c checksums.txt        -> 13 个文件全部 OK，RC=0
./preflight.sh                    -> 预检通过: 0 项 FAIL, 0 项 WARN，RC=0
./driver/install.sh --check       -> RC=0，平台/文件/签名/依赖检查通过
```

最终就绪态 `./preflight.sh` 完整输出（无采集进程、节点空闲、`isp_service` 运行中）：

```text
=== 平台 ===
  [PASS] 架构 aarch64
  [PASS] 板型匹配: D-Robotics RDK S600 MCB V0p2
  [PASS] 内核 6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty
  [PASS] 系统 Ubuntu 24.04
  [PASS] hobot-camera 5.0.1-20260211202307
  [PASS] hobot-configs 5.0.1-20260211203032
  [PASS] hobot-multimedia 5.0.1-20260304184817

=== 包文件 ===
  [PASS] 存在 driver/ko/max96712.ko
  [PASS] 存在 driver/ko/max96717.ko
  [PASS] 存在 driver/ko/og02b10.ko
  [PASS] 存在 driver/dtb/rdk-s600-mcb-v0p2.dtb
  [PASS] 存在可执行 preflight.sh
  [PASS] 存在可执行 driver/install.sh
  [PASS] 存在可执行 driver/load_modules.sh
  [PASS] 存在可执行 driver/uninstall.sh
  [PASS] checksums.txt 全量校验通过

=== 内核模块绑定 ===
  [PASS] max96712.ko vermagic 构建号匹配
  [PASS] max96712.ko 带 D-Robotics 厂商 PKCS#7 签名
  [PASS] max96717.ko vermagic 构建号匹配
  [PASS] max96717.ko 带 D-Robotics 厂商 PKCS#7 签名
  [PASS] og02b10.ko vermagic 构建号匹配
  [PASS] og02b10.ko 带 D-Robotics 厂商 PKCS#7 签名
  [PASS] max96712.ko 依赖 lpwm_sync

=== 依赖模块与工具 ===
  [PASS] 依赖 lpwm_sync 可用
  [PASS] 依赖 hobot_camsys_adapter 可用
  [PASS] 依赖 vid_v4l2 可用
  [PASS] 依赖 v4l_mipicsi 可用
  [PASS] 依赖 v4l2_cim 可用
  [PASS] 依赖 hobot_isp_v4l2 可用
  [PASS] 依赖 pym_v4l_drv 可用
  [PASS] 依赖 gdc_v4l_drv 可用
  [PASS] 依赖 hobot_ynr_v4l2 可用
  [PASS] 依赖 videobuf2-common 可用
  [PASS] 依赖 videobuf2-v4l2 可用
  [PASS] 依赖 videobuf2-memops 可用
  [PASS] 依赖 videobuf2-dma-contig 可用
  [PASS] 依赖 v4l2-mem2mem 可用
  [PASS] 找到 isp_service
  [PASS] 工具 depmod 可用
  [PASS] 工具 v4l2-ctl 可用
  [PASS] 工具 media-ctl 可用
  [PASS] 工具 fuser 可用

=== 安装状态 ===
  [PASS] 已安装 /lib/modules/6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty/updates/max96712.ko（与本包一致）
  [PASS] 已安装 /lib/modules/6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty/updates/max96717.ko（与本包一致）
  [PASS] 已安装 /lib/modules/6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty/updates/og02b10.ko（与本包一致）
  [PASS] /boot/hobot/rdk-s600-mcb-v0p2.dtb 与本包一致
  [PASS] extlinux.conf 含 domufdt /hobot/rdk-s600-mcb-v0p2.dtb

=== 运行态设备树 ===
  [PASS] 运行态设备树包含 MAX96712/MAX96717/4×OG02B10 节点
  [PASS] max96712@29 phy_speed=2500
  [PASS] max96712@29 trig_src=0 / trig_mode=1 / soc_trig_pin=5
  [PASS] max96712@29 pwms 指向 lpwm0 ch0，周期 33333000ns
  [PASS] max96717_prim@42 为主串行器节点（is-prim-ser，rx_index=0，init-addr=0x42）
  [PASS] 4×MAX96717 link-port=0..3 / rx_index=0 / init-addr=0x42
  [PASS] 4×OG02B10 addr=0x20 / 1600×1301 / 0x1e / 2lane / MFP reset=5 trigger=7 flash=0xffffffff
  [PASS] mipi_host0 port0..3 lane-rate=10000
  [PASS] I2C1 上 des1 相机节点均为 disabled（避免重复探测）

=== 运行态相机栈（可选） ===
  [PASS] HBN 相机栈未加载
  [PASS] V4L2 相机模块已加载
  [PASS] og02b10 subdev 已绑定 4/4（0-0011..0014）
  [PASS] hobot_camsys_adapter mops=ion
  [PASS] isp_service 运行中
  [PASS] 1600x1302 NV16 视频节点 4 个: /dev/video2 /dev/video3 /dev/video4 /dev/video5
  [PASS] 视频节点未被占用

预检通过: 0 项 FAIL, 0 项 WARN
```

最终就绪态 `./driver/install.sh --check` 输出：

```text
[INFO] 板型匹配: D-Robotics RDK S600 MCB V0p2
[INFO] 内核匹配: 6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty
[INFO] 模块签名与 vermagic 检查通过（构建号 6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty）
[INFO] 找到 isp_service
[INFO] 检查通过：平台、文件、模块签名/绑定、系统依赖均满足安装条件
[INFO] 未做任何修改。执行 sudo ./driver/install.sh 进行安装。
```

### 6.2 安装、冷启动加载与回滚

**安装前（旧 ISX031 DTB 运行态）**：

- `./preflight.sh`：`预检通过: 0 项 FAIL, 8 项 WARN`，RC=0。WARN 为 3 个 updates
  模块尚未安装、`/boot/hobot/rdk-s600-mcb-v0p2.dtb` 与本包不一致、运行态设备树缺少
  OG02B10 节点、`og02b10 subdev` 绑定 0/4、`isp_service` 未运行、匹配
  1600×1302 NV16 节点 0/4。
- `sudo ./driver/install.sh --check`：RC=0，输出
  `[INFO] 检查通过：平台、文件、模块签名/绑定、系统依赖均满足安装条件` 和
  `[INFO] 未做任何修改。执行 sudo ./driver/install.sh 进行安装。`

**首次安装**：

- `sudo ./driver/install.sh`：RC=0。输出关键行：
  - 首次安装前快照：`driver/backup/pre-install`
  - 本次安装前备份：`driver/backup/20261017_182818`
  - WARN：系统内核树自带同名 `max96712.ko`/`max96717.ko`，`updates/` 优先
  - 安装 `updates/max96712.ko`、`updates/max96717.ko`、`updates/og02b10.ko` 及
    `/boot/hobot/rdk-s600-mcb-v0p2.dtb`，执行 `depmod -a`
  - `modinfo -n max96712/max96717/og02b10` 均指向 `updates/`
- 安装后实测 SHA256：
  - `/boot/hobot/rdk-s600-mcb-v0p2.dtb`：`eec0880e2eebfa366af8e467aa2eb9eda9c8fea8901dc86beb34d8fef3a7c019`
  - `updates/max96712.ko`：`a70489c2e55c5cdee6b10b11ca88120d5d10700bd8a25185994e77f5156a217f`
  - `updates/max96717.ko`：`c9783a40a7c635b1c4ea2c1aafbe407a75c5ebfbb6c42b5f8782281d606427b2`
  - `updates/og02b10.ko`：`3c1c5de892d1be440776ef93e85d704590d809b25ea72bd8eb5e931dc3343d6c`

**重启后首次冷启动（安装生效，尚未加载 V4L2 栈）**：

- `./preflight.sh`：`预检通过: 0 项 FAIL, 2 项 WARN`，RC=0；WARN 为
  `isp_service` 未运行、匹配 1600×1302 NV16 节点只有 1/4。
- `sudo ./driver/load_modules.sh`：RC=0（板端 RTC 2026-10-17 18:55 前后）。关键输出：
  - 卸载系统默认 HBN 模块 `hobot_isp` / `hobot_cim` / `hobot_mipidbg` /
    `hobot_mipicsi` / `hobot_pym_jplus` / `hobot_gdc` / `hobot_ynr`
  - `[INFO] 卸载 og02b10`
  - `[INFO] 保留已加载的 serdes 模块（运行中不卸载 max96717/max96712）`
  - `[INFO] modprobe max96712`、`[INFO] max96717 已加载，跳过`、
    `[INFO] modprobe og02b10`
  - `[INFO] og02b10 已全部绑定 4/4，继续加载 V4L2 栈`
  - 依次加载 `v4l_mipicsi`、`v4l2_cim`、`hobot_isp_v4l2`、`pym_v4l_drv`、
    `gdc_v4l_drv`、`hobot_ynr_v4l2`、`vid_v4l2 scene=0`
  - 状态：`HBN 模块: 0 个已加载（应为 0）`、`mops: ion`、
    `og02b10 subdev: 4/4 已绑定`、`isp_service: 运行中 (pid 5575 )`
  - 4 个 1600×1302 NV16 节点均为 Size Image 4166400；`media-ctl` 拓扑显示
    `og02b10 0-0011..0014 -> mipi_host0-0..3 -> cim0-0..3 -> vs-video2..5`

**就绪态幂等加载复测（2026-12-22 主机日期，板端 RTC 19:40 前后）**：

- 先按精确 PID 停止原先运行中的 `isp_service`，执行
  `bash driver/load_modules.sh --no-isp-service`：RC=0，输出
  `[INFO] V4L2 相机栈已就绪，HBN 未加载，跳过切换`、
  `[INFO] 按参数跳过启动 isp_service`；状态
  `HBN 模块: 0 个已加载（应为 0）`、`mops: ion`、`og02b10 subdev: 4/4 已绑定`、
  `isp_service: 未运行`。
- 再执行默认 `bash driver/load_modules.sh`：RC=0，输出
  `[INFO] V4L2 相机栈已就绪，HBN 未加载，跳过切换`、
  `[INFO] 启动 isp_service（日志 /tmp/isp_service.log）`、
  `[INFO] isp_service 已启动`；状态
  `isp_service: 运行中 (pid 34957 )`。`pgrep -a -x isp_service` 显示
  `34957 /usr/bin/isp_service`（验证板无对应 systemd unit，
  `systemctl is-active isp_service` 显示 `inactive`，脚本/预检以进程存在为准）。
- 以上两次加载同时确认 3 个模块运行路径均来自 `updates/`，4 路节点格式不变；
  未卸载/重载 serdes 或 V4L2 平台驱动。

**回滚与重新安装**：

- `sudo ./driver/uninstall.sh`：RC=0。输出关键行：
  - `[INFO] 使用备份恢复: driver/backup/pre-install`
  - `[INFO] 删除 updates/max96712.ko（安装前不存在）`
  - `[INFO] 删除 updates/max96717.ko（安装前不存在）`
  - `[INFO] 删除 updates/og02b10.ko（安装前不存在）`
  - `[INFO] 恢复 /boot/hobot/rdk-s600-mcb-v0p2.dtb`
  - `已执行 depmod -a`；`回滚完成。重启后生效`
  - 回滚后 `modinfo -n max96712/max96717` 回退到系统内核树
    `kernel/drivers/media/i2c/`，`modinfo og02b10` 报
    `ERROR: Module og02b10 not found.`；DTB SHA256 恢复为
    `69038e39ec6f9b5dc56c573f4ec8e218a8a19a7d468c008e04ebff08de480532`。
- 随后 `sudo ./driver/install.sh --check`：RC=0；`sudo ./driver/install.sh`：
  RC=0，备份 `driver/backup/20261017_185801`，重新安装后 `.ko` 与 DTB 的 SHA256
  与上表一致，`modinfo -n` 再次指向 `updates/`。
- 回滚后备份目录保留 `driver/backup/{pre-install,20261017_182818,20261017_185801}`，
  其中 DTB 均为 293,281 B、原始 ISX031 DTB（SHA256 `69038e39...`）；
  `pre-install/.snapshot` 存在。重启以恢复默认 HBN 栈的完整路径未在本次执行
  （见第 8 节）。

## 7. 四路并发采集、首帧与 30 分钟稳定性

### 7.1 四路并发 30 帧落盘

2026-10-17 板端 RTC 19:36:41–19:36:42（soak 结束后，四路节点空闲）。四路并发执行
`v4l2-ctl -d /dev/videoN --set-fmt-video=width=1600,height=1302,pixelformat=NV16
--stream-mmap --stream-count=30 --stream-to=<文件>`，结果：

```text
cam2 rc=0 bytes=124992000 md5=21666f0da5906551d0e110c8d444d50e
cam3 rc=0 bytes=124992000 md5=f0f3252862710a0953c5803ee842b9fb
cam4 rc=0 bytes=124992000 md5=731db8dbc6ded1ba33a6c816554ec59a
cam5 rc=0 bytes=124992000 md5=5ca0a3b14be0bfbedfc8e60773073e0f
```

四个文件均为 30 帧 × 4,166,400 B = 124,992,000 B，MD5 互不相同。首帧 Y/UV 统计
（Y 平面 1600×1302 = 2,083,200 像素；UV 平面 2,083,200 像素）：

```text
cam2 bytes=124992000 frames=30
cam2 f0 Y min=0 max=255 mean=86.456 zero=1630/2083200 nonzero=99.92% UVmean=126.993
cam2 f1 Y min=0 max=255 mean=86.454 zero=1627/2083200 UVmean=126.994
cam3 bytes=124992000 frames=30
cam3 f0 Y min=0 max=255 mean=88.976 zero=1620/2083200 nonzero=99.92% UVmean=127.025
cam3 f1 Y min=0 max=255 mean=88.975 zero=1637/2083200 UVmean=127.029
cam4 bytes=124992000 frames=30
cam4 f0 Y min=0 max=255 mean=92.889 zero=1589/2083200 nonzero=99.92% UVmean=127.594
cam4 f1 Y min=0 max=255 mean=92.889 zero=1590/2083200 UVmean=127.592
cam5 bytes=124992000 frames=30
cam5 f0 Y min=0 max=255 mean=86.152 zero=1615/2083200 nonzero=99.92% UVmean=127.350
cam5 f1 Y min=0 max=255 mean=86.159 zero=1613/2083200 UVmean=127.354
```

四路第 0 帧均为有效非黑图像（Y 非零像素 99.92%，UV 均值约 127），第 1 帧与第 0 帧
统计一致；将四路首帧 Y 平面导出联系表目视确认四路为互不相同的真实场景。做图像
统计/算法时仍建议丢弃开流首帧，不依赖第 0 帧状态判断出流是否正常。

### 7.2 30 分钟四路并发连续取流 soak

2026-10-17 板端 RTC 19:05:40–19:35:43（`date +%s` 1792235140→1792236943，
实际持续 1803 s）。四路并发执行 `v4l2-ctl -d /dev/videoN
--set-fmt-video=width=1600,height=1302,pixelformat=NV16 --stream-mmap=4
--stream-count=54000 --stream-to=/dev/null`，采集期间每 60 s 采样一次系统状态
（共 30 个采样点）：

```text
video2 rc=0 end=1792236943
video3 rc=0 end=1792236943
video4 rc=0 end=1792236943
video5 rc=0 end=1792236943
```

- 四路各 54,000 帧、rc 均为 0；四路 `v4l2-ctl` 进度行均为 `29.96 fps`
  （每路 1802 行全部为 29.96）。按总时长 1803 s 计算四路整体平均
  `54000 / 1803 = 29.9501 fps`。
- 30 个采样点（1792235140–1792236891，跨度 1751 s）：
  - `isp_service` PID 恒定 `5884`，VmRSS 恒定 `3328 kB`，打开 fd 数恒定 `4`；
  - 最高温度采样 `42.793–45.370 °C`，均值 `43.548 °C`；
  - dmesg 匹配
    `og02b10.*(error|fail)|max96712.*(error|fail)|max96717.*(error|fail)|cim0.*(timeout|fail)|mipi_host.*(timeout|fail)`
    的计数 30 次均为 `85`，无新增匹配错误（85 为启动阶段已有的
    `og02b10_init parse dt failed`、`Failed to read phy_type: -22, fixed 0, dphy`、
    `check phy stop state lane=4 ... notimeout=0` 等已知初始化日志）。
  - 各通道 `/proc/<v4l2-pid>/io` 的 `wchar` 增量（采样首→末）：
    - video2：218,602,747,953 B ≈ 52,468.0 帧，29.9646 fps
    - video3：218,606,909,490 B ≈ 52,469.0 帧，29.9652 fps
    - video4：218,602,747,953 B ≈ 52,468.0 帧，29.9646 fps
    - video5：218,602,747,953 B ≈ 52,468.0 帧，29.9646 fps
- soak 结束后检查无残留 `v4l2-ctl`/采集/`gst-plugin-scan` 进程，`og02b10-soak.service`
  为 `inactive`；随后完成 7.1 的 30 帧落盘和 3 轮同步测量。

## 8. 未覆盖项与限制

1. **并发探测 `/dev/video*` 的卡死风险已实测确认**：`vid_v4l2` 的 `vb2_ops`
   缺少 `wait_prepare`/`wait_finish`，取流期间任何并发打开/探测节点都可能导致
   四路卡死并触发 hung_task panic；使用本包时必须保证同一时间只有一组采集，
   预检/工具扫描在采集结束后执行。该问题属于系统 `vid_v4l2`/V4L2 栈行为，本包
   驱动/脚本未修改系统模块。
2. **运行中卸载 serdes 会死锁**：`max96717`/`max96712` 的 remove 路径在本 RT
   内核会触发 `rtmutex deadlock`；本包通过保留已加载 serdes 规避，未修改
   serdes 驱动本身。相机异常时恢复方式为重启整机后重新运行 `load_modules.sh`。
3. **未执行 `uninstall.sh` 后重启恢复默认 HBN 栈的完整路径**：已实测
   `uninstall.sh` 返回 0、删除 `updates/` 模块并恢复安装前 ISX031 DTB；随后已重新
   安装本包并重启验证 OG02B10。回滚后的默认 HBN 启动路径需在允许重启时按现场
   流程补测。
4. **同步相位重复性**：干净启动后 3 轮四路 120 帧 capture4 测量的模帧相位跨度
   为 7.294 / 7.310 / 7.329 ms（轮间漂移 ≤0.035 ms），独立 `v4l2-ctl` 交叉验证
   为 7.545 ms；仅覆盖单板单次启动状态，未覆盖多次冷重启后的相位漂移。早先
   panic 前单次测量曾得到 0.616 ms 相位差，干净重启后未复现，不能作为保证值。
   若应用要求严格同步，应追加示波器/GPIO/曝光时序等硬件验证，不能仅凭 V4L2 EOF
   时间戳宣称亚毫秒级硬件同步保证。
5. **未覆盖多板/多模组/不同线束的一致性**：30 帧落盘、同步测量和 30 分钟 soak
   均在单一验证板、单套四目 OG02B10 模组上完成。
6. **首次测试窗口曾出现并发探测导致的卡死 panic**（第 5 节）；清理后 30 分钟
   soak 及所有复测均正常，但不能据此宣称任意开关流/并发访问时序下零风险。
7. **本地 `openarm-camera-v4l2` / `openarm-camera-web` 服务保持禁用**：验证板上
   这两个服务与 OG02B10 拓扑冲突，未在启用状态下验证本包；如需启用需先评估
   拓扑/占用冲突。
8. **未覆盖超过 30 分钟的更长时间稳定性**及高温/低温环境测试。

## 9. 发布二进制与交付包校验范围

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

板上只读复检可在包目录执行（确认无采集进程后）：

```sh
sha256sum -c checksums.txt
./preflight.sh
sudo ./driver/install.sh --check
```
