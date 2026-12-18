# 上板验证记录

- 日期：2026-12-18（主机日期；板端 RTC 为 2026-10-17，备份目录时间戳按板端时间）
- 平台：D-Robotics RDK S100P V1P0
- 系统：Ubuntu 22.04.5 LTS
- 内核：`6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty`
- 系统包：`hobot-camera 4.0.5-20260226134124`、`hobot-configs 4.0.5-20260211104956`、
  `hobot-multimedia 4.0.5-20260211103855`、`hobot-multimedia-dev 4.0.5-20260317191728`
- 相机：1× MAX96712（I2C-3 `0x29`）+ 4× MAX96717 + 4× ISX031
- 触发：MAX96712 LPWM0 ch2，33,333,000 ns / 10,000 ns，backchannel 到 MFP8

验证在实机上完成：安装 → 重启 → `load_modules.sh`（卸载 HBN、加载 V4L2）→
四路取流/帧率 → 幂等性 → 卸载 → 重启恢复 HBN → 重装 → 再次加载 → 快速取流。

## 1. 驱动与节点

`load_modules.sh` 完整输出显示：

```text
HBN 模块: 0 个已加载（应为 0）
mops: ion
isx031 subdev: 4/4 已绑定
isp_service: 运行中 (pid 4693 )
```

加载的相机相关模块：

```text
max96712 / max96717 / isx031
vid_v4l2
v4l2_cim
v4l_mipicsi
hobot_isp_v4l2
pym_v4l_drv
gdc_v4l_drv
hobot_ynr_v4l2
lpwm_sync
hobot_camsys_adapter
```

三个 serdes/sensor 模块解析到 `updates/`：

```text
max96712 -> /lib/modules/6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty/updates/max96712.ko
max96717 -> .../updates/max96717.ko
isx031  -> .../updates/isx031.ko
```

`/dev/video0..5` 均存在；`/dev/video0`、`/dev/video1` 无有效采集格式（未使用节点），
四路 ISX031 对应 `/dev/video2..5`：

```text
Format Video Capture:
	Width/Height      : 1920/1536
	Pixel Format      : 'NV16' (Y/UV 4:2:2)
	Field             : None
	Bytes per Line    : 1920
	Size Image        : 5898240
	Colorspace        : sRGB
```

`media-ctl -p -d /dev/media0` 拓扑：

```text
entity 570: isx031 3-0034 -> mipi_host4-0 -> cim4-0 -> vs-video2
entity 568: isx031 3-0035 -> mipi_host4-1 -> cim4-1 -> vs-video3
entity 566: isx031 3-0036 -> mipi_host4-2 -> cim4-2 -> vs-video4
entity 564: isx031 3-0037 -> mipi_host4-3 -> cim4-3 -> vs-video5
```

dmesg 中 V4L2 绑定阶段出现：

```text
find sensor_node isx031_a@34,vc=0
find sensor_node isx031_b@35,vc=1
find sensor_node isx031_c@36,vc=2
find sensor_node isx031_d@37,vc=3
v4l-csi 37c20000.mipi_host: Successfully found sensor entity, name=isx031 3-0034, vc=0
v4l-csi 37c20000.mipi_host: Successfully found sensor entity, name=isx031 3-0035, vc=1
v4l-csi 37c20000.mipi_host: Successfully found sensor entity, name=isx031 3-0036, vc=2
v4l-csi 37c20000.mipi_host: Successfully found sensor entity, name=isx031 3-0037, vc=3
```

四路采集节点按 `1920x1536 NV16` / `Size Image 5898240` 配置。

## 2. GMSL 链路与串行器地址

dmesg 确认四条 GMSL link 全部锁定：

```text
max96712 3-0029: phy_type=dphy, phy_speed=2500
max96712 3-0029: gmsl_rate=3Gbps
max96712 3-0029: max96712 init done
max96712 3-0029: max96712 link 0x1 locked, lock time is 0ms
max96712 3-0029: max96712 link 0x2 locked, lock time is 0ms
max96712 3-0029: max96712 link 0x4 locked, lock time is 0ms
max96712 3-0029: max96712 link 0x8 locked, lock time is 0ms
```

四个串行器 `init-addr` 均为 `0x40`，运行地址为各自设备树 reg 地址
`0x40/0x42/0x43/0x44`：

```text
max96717 3-0040: max96717_set_pipe datatype=0x1e, 4lane, pipeZ, sensor_vc0
max96717 3-0042: max96717_set_pipe datatype=0x1e, 4lane, pipeZ, sensor_vc0
max96717 3-0043: max96717_set_pipe datatype=0x1e, 4lane, pipeZ, sensor_vc0
max96717 3-0044: max96717_set_pipe datatype=0x1e, 4lane, pipeZ, sensor_vc0
```

四颗 sensor 均 probe 成功：

```text
isx031_probe end, width=1920, height=1536, data_type=0x1e, mfp_flash=3, mfp_reset=0, mfp_trigger=8
```

## 3. FSYNC 触发

取流开始时 dmesg 确认触发配置与 backchannel MFP8 下发：

```text
max96712 3-0029: max96712_trigger_cfg set lpwm sync period=33333000ns, duty=10000ns, calculate offset=10us
max96712 3-0029: max96712_trigger_cfg set lpwm trig_src=0, trig_mode=1
max96717 3-0040: max96717_mfp_cfg gpio_index:8, gpio_id:1, GPIO_RX_GMSL mode
max96717 3-0042: max96717_mfp_cfg gpio_index:8, gpio_id:1, GPIO_RX_GMSL mode
max96717 3-0043: max96717_mfp_cfg gpio_index:8, gpio_id:1, GPIO_RX_GMSL mode
max96717 3-0044: max96717_mfp_cfg gpio_index:8, gpio_id:1, GPIO_RX_GMSL mode
max96712 3-0029: max96712_mfp_cfg tx_mode port:0, gpio_index:5,gpio_id:1
max96712 3-0029: max96712_mfp_cfg tx_mode port:1, gpio_index:5,gpio_id:1
max96712 3-0029: max96712_mfp_cfg tx_mode port:2, gpio_index:5,gpio_id:1
max96712 3-0029: max96712_mfp_cfg tx_mode port:3, gpio_index:5,gpio_id:1
max96712 3-0029: max96712_trigger_cfg period(33333000ns) and duty(10000ns) has configed
max96712 3-0029: max96712 force stream on
mipi_host4-0 call isx031 3-0034 s_stream, enable=1
mipi_host4-1 call isx031 3-0035 s_stream, enable=1
mipi_host4-2 call isx031 3-0036 s_stream, enable=1
mipi_host4-3 call isx031 3-0037 s_stream, enable=1
```

停止取流时四条流全部 `enable=0` 并 `max96712 force stream off`。
本次验证**未测量四路帧时间戳同步精度**；只验证了触发配置与出流开关日志。

## 4. MIPI PHY 参数问题与修复（关键）

首次使用旧参数（`phy_speed=1200`、`lane-rate=4800`）取流时 dmesg 报：

```text
cim4 ipi0 height error vcnt1024
ipi_drop. overflow
bndry_frm_fatal
cim_s_stream wait sensor frame end failed
```

随后 CIM 反复 reset/timeout，无有效图像。

将 DTB 改为与 S600 一致的 `phy_speed=2500`、`lane-rate=10000` 并加入
`gmsl-rate=3`、`init-addr=0x40` 后，取流开始 dmesg 为：

```text
[RX4]: 4 lane 1920x1536 30fps datatype 0x1e
[RX4]: ipiclk set 624983040 get 600000000
[RX4]: dphy 10000Mbps/4lane: ppi 8bit settle 0
[RX4][PHY][CDPHY]: mipi_rx_cdphy_dphy_initialize v7.07b, lanerate:2500
[RX4][PHY][CDPHY]: PHY ready
```

取流/停止全过程无 `height error`、`bndry_frm_fatal`、`ipi_drop` 或 timeout。

## 5. HBN 卸载与 V4L2 加载

### 5.1 重启后的默认状态

安装 DTB/模块后重启，系统默认启动 HBN 栈：

- 7 个 HBN 模块在内存：`hobot_isp`、`hobot_cim`、`hobot_mipidbg`、`hobot_mipicsi`、
  `hobot_pym_jplus`、`hobot_gdc`、`hobot_ynr`；
- 无 `/dev/video*`，`isp_service` 未运行；
- 开机 dmesg 出现 `isx031 3-003x: isx031_init parse dt failed` 噪声，为 udev 在
  HBN 上下文加载 `updates/` 中 `isx031` 的预期行为。

### 5.2 `load_modules.sh` 切换

首次执行：

```text
[INFO] 卸载 HBN 相机模块（hobot_isp hobot_cim hobot_mipidbg hobot_mipicsi hobot_pym_jplus hobot_gdc hobot_ynr）
[INFO]   已卸载 hobot_isp
...
[INFO] HBN 模块已全部卸载
[INFO] 卸载 isx031
[INFO] 卸载 max96717
[INFO] 设置 mops=ion
[INFO] modprobe max96712
[INFO] modprobe max96717
[INFO] modprobe isx031
[INFO] modprobe v4l_mipicsi
[INFO] modprobe v4l2_cim
[INFO] modprobe hobot_isp_v4l2
[INFO] modprobe pym_v4l_drv
[INFO] modprobe gdc_v4l_drv
[INFO] modprobe hobot_ynr_v4l2
[INFO] modprobe vid_v4l2 scene=0
[INFO] isp_service 已启动
```

`videobuf2-*` 与 `v4l2-mem2mem` 由系统预加载，脚本检测到后跳过。结果：HBN 0 个、
`mops=ion`、subdev 4/4、4 个 1920×1536 NV16 视频节点（`/dev/video2..5`）、
`isp_service` 运行，退出码 0。

### 5.3 幂等性

就绪状态下再次运行 `load_modules.sh`：

```text
[INFO] V4L2 相机栈已就绪，HBN 未加载，跳过切换
[INFO] isp_service 已在运行
```

`isp_service` PID 保持 4693，未重新卸载/加载任何模块；脚本逻辑返回 0。

## 6. 四路并发取流

### 6.1 成功结果（30 帧）

```sh
for i in 2 3 4 5; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1920,height=1536,pixelformat=NV16 \
        --stream-mmap --stream-count=30 --stream-to="/tmp/isxcam$i.raw" &
done
wait
```

| 节点 | 帧数 | 文件大小（字节） | 文件 MD5 |
|---|---|---|---|
| `/dev/video2` | 30 | 176,947,200 | `f1a7fa7e681726d8b91cf74fe10c4b08` |
| `/dev/video3` | 30 | 176,947,200 | `23c2d8602a2f1e9bfdb494f55de563fc` |
| `/dev/video4` | 30 | 176,947,200 | `ad2e9a7ac2ef9d73c274369f535bed36` |
| `/dev/video5` | 30 | 176,947,200 | `0775009393762227c3b7749c61ec0e80` |

四路 MD5 互不相同。每帧 1920×1536×2 = 5,898,240 字节，30 帧 = 176,947,200 字节。

逐帧统计（30 帧文件，Y 平面 1920×1536=2,949,120 字节，UV 平面同样大小）：

| 节点 | 帧 0 | 帧 1 | 帧 29 |
|---|---|---|---|
| `/dev/video2` | Y mean 16.0 / std 0.0，UV mean 128.0，sha1 `c4e6bd03f280` | Y 0–255，mean 89.2，std 62.8，UV mean 126.3，sha1 `6451e45b13e6` | Y 0–254，mean 100.5，std 52.6，UV mean 128.1，sha1 `9ed05030d011` |
| `/dev/video3` | Y mean 16.0 / std 0.0，UV mean 128.0，sha1 `c4e6bd03f280` | Y 0–255，mean 96.6，std 66.6，UV mean 126.6，sha1 `da65a390f64e` | Y 0–255，mean 101.8，std 53.8，UV mean 129.1，sha1 `0069234e3051` |
| `/dev/video4` | Y mean 16.0 / std 0.0，UV mean 128.0，sha1 `c4e6bd03f280` | Y 0–255，mean 89.2，std 58.0，UV mean 126.1，sha1 `3b61c9fb1bca` | Y 0–255，mean 105.7，std 50.9，UV mean 127.9，sha1 `a3449dc7a4ed` |
| `/dev/video5` | Y mean 16.0 / std 0.0，UV mean 128.0，sha1 `c4e6bd03f280` | Y 4–255，mean 130.4，std 53.6，UV mean 126.0，sha1 `195e0612d4c6` | Y 2–255，mean 112.9，std 46.1，UV mean 128.2，sha1 `7c82cb750879` |

**首帧现象**：四路第 0 帧均为受限范围黑帧（Y=16、UV=128、std=0），从第 1 帧起
画面有内容且四路互不相同。应用需丢弃首帧。

### 6.2 帧率与 300 帧写盘注意事项

四路并发各 300 帧到 `/dev/null`：

```sh
for i in 2 3 4 5; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1920,height=1536,pixelformat=NV16 \
        --stream-mmap --stream-count=300 --stream-to=/dev/null &
done
wait
```

结果：四个进程退出码 0，墙钟 `ELAPSED_MS=10208`；每个节点 `v4l2-ctl` 报告：

```text
--- video2 ---
29.86 fps
29.88 fps
30.00 fps
--- video3 ---
29.86 fps
29.88 fps
30.00 fps
--- video4 ---
29.86 fps
29.88 fps
30.00 fps
--- video5 ---
29.86 fps
29.88 fps
30.00 fps
```

取流期间 dmesg 共 204 行，只有正常 `cim_set_ipi_soft_reset ipi0..3 reset done`，
无 `height error`、`ipi_drop`、`bndry_frm_fatal`、`request buffer fail`。

反例：四路并发各 300 帧写文件（约 7.08 GB）时，板载存储写入带宽成为瓶颈，
`v4l2-ctl` 显示约 2.37–2.50 fps，dmesg 出现
`cim_config_next_frame_addr cim4 ipi_channel1 request buffer fail` 与
`cim_handle_wch_done_status ... skip next_frame`。这是落盘 I/O 回压而非相机帧率，
因此帧率测量使用 `--stream-to=/dev/null`，落盘验证使用 30 帧（707 MB）。

## 7. 安装、卸载与重装循环

1. **首次安装**：`install.sh --check` 返回 0；`install.sh` 返回 0，创建
   `driver/backup/pre-install/` 与 `driver/backup/<时间戳>/`，安装 3 个 `.ko` 到
   `updates/` 与 DTB，`modinfo -n` 全部指向 `updates/`；系统内核树同名模块
   （`kernel/drivers/media/i2c/max96712.ko`、`max96717.ko`、`isx031.ko`）
   给出 WARN。
2. **重启加载**：重启后为 HBN 默认状态；`load_modules.sh` 成功，四路出流。
3. **卸载**：`uninstall.sh` 返回 0，使用 `driver/backup/pre-install/`，删除
   `updates/` 下 3 个模块（安装前不存在），恢复 `/boot/hobot/rdk-s100p-v1p0.dtb`
   为安装前快照（系统镜像 DTB，SHA256
   `c515d72f77e6802feaabb08e38f06254d01b15858f14a5a04052fba4462e26f4`），
   `depmod -a`；`updates/` 目录被移除，`modinfo -n` 回到
   `kernel/drivers/media/i2c/` 下的系统模块。重启后回到 HBN 默认状态，无
   `/dev/video*`。
4. **重装**：安装最终包并重启、加载、取流、预检，见第 8 节。

回滚注意事项：验证板首次安装前板端为系统镜像 DTB（`c515...`），该 DTB 本身
**已包含旧版 ISX031 节点**（`phy_speed=1200`、`lane-rate=4800`），不是无相机节点
的 DTB；回滚后 `/proc/device-tree` 仍能看到 `isx031_*` 节点，但运行态
`phy_speed=0x4b0` 且无 `init-addr`/`gmsl-rate`，HBN 默认栈可启动，V4L2 取流需
重新安装本包 DTB。干净板卡首次安装会把当时板端 DTB 存入 `pre-install/`；若安装前
已手工替换 DTB，则快照不是系统镜像 DTB。

## 8. 预检与最终包复检

| 阶段 | 命令 | 结果 |
|---|---|---|
| 安装前预检 | `preflight.sh` | 返回 0，0 FAIL / 12 WARN（未安装的模块/DTB、旧运行态 DTB 参数、HBN 默认栈等预期提示） |
| 安装检查 | `install.sh --check` | 返回 0，写出“检查通过”；包含板型/内核/模块签名/vermagic 检查 |
| 安装 | `sudo ./driver/install.sh` | 返回 0；创建 `backup/pre-install` 与 `backup/20261017_145627`；安装 3 个 `.ko` 与 DTB；`modinfo -n` 指向 `updates/`；系统同名模块给出 3 条预期 WARN |
| 安装后重启、加载前 | `preflight.sh` | 返回 0，0 FAIL / 5 WARN；HBN 运行、V4L2 未加载、subdev 0/4、isp_service 未运行、无视频节点等为预期 WARN |
| 加载 | `sudo ./driver/load_modules.sh` | 返回 0；HBN 7→0，isx031 subdev 4/4，`isp_service` pid 4629；`/dev/video2..5` 为 1920×1536 NV16、Size Image 5,898,240 |
| 加载后 | `preflight.sh` | 返回 0，**0 FAIL / 0 WARN**；平台/内核/系统包、模块签名、依赖、安装状态、DTB、运行态设备树、HBN 0、V4L2 已加载、subdev 4/4、mops=ion、isp_service、4 个 NV16 节点、节点未占用均 PASS |
| 幂等加载 | 再次 `sudo ./driver/load_modules.sh` | 返回 0；输出“V4L2 相机栈已就绪，HBN 未加载，跳过切换 / isp_service 已在运行”，PID 4629 保持不变 |
| 最终包校验 | `sha256sum -c checksums.txt` | 全部 `OK` |
| 最终包只读复检 | `./preflight.sh` / `install.sh --check` | 0 FAIL / 0 WARN；`install.sh --check` 返回 0 |

### 8.1 最终包实机复检记录（2026-12-18）

干净目录 `/home/sunrise/isx_final/四目isx031`（无历史备份）：

- `sha256sum -c checksums.txt`：全部 `OK`；
- `install.sh --check` RC=0；`install.sh` RC=0；重启后 `/boot/hobot/rdk-s100p-v1p0.dtb`
  SHA256 = `22c7cb22c7bbf2e61cc39c7b9f03dad2000fe579579c77cfc623807e467b46dc`；
- 重启后默认 HBN 栈：7 个 HBN 模块 + `isx031`/`max96717`（系统树模块）加载，
  无 `/dev/video*`，无 `isp_service`；`preflight.sh` 为 0 FAIL / 5 WARN；
- `load_modules.sh` RC=0：`updates/` 下 3 个模块生效，HBN 0，subdev 4/4，
  `isp_service` pid 4629，`preflight.sh` 为 **0 FAIL / 0 WARN**；
- 四路并发各 30 帧最终复测：

| 节点 | 帧数 | 大小（字节） | 文件 MD5 | 帧 1 Y mean/std | 帧 29 Y mean/std |
|---|---|---|---|---|---|
| `/dev/video2` | 30 | 176,947,200 | `b0f75f616b5569702d079574f7e9d894` | 89.8 / 59.6 | 104.4 / 50.9 |
| `/dev/video3` | 30 | 176,947,200 | `97c6490786f133aa2cab6793ade7688b` | 95.1 / 65.3 | 101.5 / 53.7 |
| `/dev/video4` | 30 | 176,947,200 | `b0e5bf80454bffb3227242df5772178b` | 90.4 / 57.8 | 106.5 / 50.3 |
| `/dev/video5` | 30 | 176,947,200 | `1574a2c17e7fcefc9258881e433b798b` | 130.9 / 52.8 | 112.5 / 46.5 |

  四路帧 0 均为 Y=16 / std 0.0、UV=128.0、sha1 `c4e6bd03f280`（首帧黑帧），
  帧 1 起四路有效且互不相同；取流 dmesg 无 `height error`、`bndry_frm_fatal`、
  `ipi_drop`、`request buffer fail`、timeout。

- 四路并发各 300 帧到 `/dev/null` 最终复测：墙钟 `ELAPSED_MS=11227`，
  四个节点均报告 29.86 / 29.88 / 30.00 fps 稳态读数；dmesg 新增 204 行，仅
  4 条正常 `cim_set_ipi_soft_reset ... reset done`，无错误。
- 再次执行 `load_modules.sh`：RC=0，跳过切换，`isp_service` PID 仍为 4629。
- 最终包文档/校验和更新后再次上传，板端 `sha256sum -c checksums.txt`、
  `./preflight.sh`（0 FAIL / 0 WARN）、`install.sh --check`（RC=0）均复检通过。

## 9. 设备树、已知现象与板级问题

### 9.1 DTB 对比

- 交付 DTB：153,645 字节，SHA256 `22c7cb22c7bbf2e61cc39c7b9f03dad2000fe579579c77cfc623807e467b46dc`，
  MD5 `0c0a160164def20794dcb05275e05f82`。
- 系统镜像 DTB（板端 `.orig` 与 `/usr/lib/linux-image-rdk-s100/hobot/rdk-s100p-v1p0.dtb`）：
  153,446 字节，SHA256 `c515d72f77e6802feaabb08e38f06254d01b15858f14a5a04052fba4462e26f4`，
  MD5 `5293e3d327db80adeb3cf43259e1ea4a`。
- 系统镜像 DTB 已含旧版 ISX031 节点；反编译语义比较，本包 DTB 的实质差异为：
  - `max96712@29`：`phy_speed` 1200→2500（`0x4b0`→`0x9c4`），新增 `gmsl-rate=3`，
    删除 `poc_en-gpios`；
  - 4× `max96717@40/@42/@43/@44`：新增 `gmsl-rate=3`、`init-addr=0x40`；
  - `mipi_host4` 四个 endpoint：`lane-rate` 4800→10000（`0x12c0`→`0x2710`）；
  - 禁用 I2C0 上的 `tpt29554a@20/@24`、`tpt29555a@27` 与 `hdmi-bridge@2b`，
    删除 I2C0 `pinctrl-1`（`pinctrl-names` 仅 `"default"`）；
  - 4× ISX031 节点属性与以太网/MDIO 无实质变化；其余 `phandle` 编号变化由属性
    增减引起。

### 9.2 首帧黑帧

见 6.1；四路开流首帧均为 Y=16、UV=128 黑帧，第 1 帧起正常。

### 9.3 300 帧落盘掉帧

见 6.2；四路 7.08 GB 写盘受 eMMC/存储带宽限制，dmesg 出现
`request buffer fail`，不是相机异常。

### 9.4 开机 `isx031_init parse dt failed`

重启后 HBN 模式下 dmesg 出现：

```text
isx031 3-0035: isx031_init parse dt failed
isx031 3-0037: isx031_init parse dt failed
isx031 3-0034: isx031_init parse dt failed
isx031 3-0036: isx031_init parse dt failed
```

这是 udev 在 HBN 设备树上下文自动加载 `updates/` 中 `isx031` 造成的预期噪声；
运行 `load_modules.sh` 后 V4L2 栈重新 probe，四条链路和四路节点均正常。

### 9.5 `/dev/video0`、`/dev/video1`

加载后也存在这两个节点，但它们是未使用的 `cim0`/`cim1` 节点，没有 1920×1536 NV16
格式；采集应使用 `/dev/video2..5`，映射以 `media-ctl` 为准。

### 9.6 偶发 eth0 SGMII 启动失败（平台已知）

同一验证板在 OG02B10 验证期间 4 次重启有 2 次出现
`serdes phy rx link up fail` / `hobot_gmac ... sgmii config failed`，随后 eth0
链路 Up 但无数据；串口执行 `sudo ip link set eth0 down; sleep 1; sudo ip link set
eth0 up` 恢复。本包 DTB 未修改以太网节点，属于板级 `hobot_gmac`/SGMII 启动竞争；
无网络时请使用串口恢复，不要仅凭短时 ping 判断系统未启动。

## 10. 发布二进制与交付包校验范围

上板安装、加载和取流使用的模块/DTB 与本包交付文件逐字节一致（SHA256 见
[docs/VERSION.md](VERSION.md)）。主机检查结果：

- 三个 `.ko` 无 `.debug_*` 段；`readelf -S` 仅见 `.text`/`.data`/`.rodata`/
  `.modinfo` 等常规段；
- `strings` 未发现主机用户目录或构建机绝对路径；
- `modinfo` 显示 vermagic 构建号一致、`sig_id: PKCS#7`、`sig_key` 为 D-Robotics
  厂商密钥；`max96712.ko` 依赖 `lpwm_sync`；
- 包内无源码、内部头文件、测试、构建脚本、调试符号、客户数据、板端密码或本机路径；
- 交付包仅含 `README.md`、`driver/README.md`、`docs/VERSION.md`、
  `docs/VERIFICATION.md`、`checksums.txt`、`.gitignore`、4 个脚本、3 个 `.ko` 和
  1 个 `.dtb`；
- `checksums.txt` 覆盖除自身外所有文件（含 `.gitignore`），主机 `sha256sum -c`
  与板端复检均通过；4 个脚本通过 `bash -n` 语法检查。

板上只读复检可在包目录执行：

```sh
sha256sum -c checksums.txt
./preflight.sh
sudo ./driver/install.sh --check
```
