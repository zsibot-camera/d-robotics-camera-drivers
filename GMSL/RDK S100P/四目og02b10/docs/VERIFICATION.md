# 上板验证记录

- 日期：2026-12-18（主机日期；板端 RTC 为 2026-10-17，备份目录时间戳按板端时间）
- 平台：D-Robotics RDK S100P V1P0
- 系统：Ubuntu 22.04.5 LTS
- 内核：`6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty`
- 系统包：`hobot-camera 4.0.5-20260226134124`、`hobot-configs 4.0.5-20260211104956`、
  `hobot-multimedia 4.0.5-20260211103855`、`hobot-multimedia-dev 4.0.5-20260317191728`
- 相机：1× MAX96712（I2C-3 `0x29`）+ 4× MAX96717 + 4× OG02B10
- 触发：MAX96712 LPWM0 ch2，33,333,000 ns / 10,000 ns，backchannel 到 MFP7

验证在实机上完成：安装 → 重启 → `load_modules.sh`（卸载 HBN、加载 V4L2）→
四路取流/帧率 → 幂等性 → 卸载 → 重启恢复 HBN → 重装 → 再次加载 → 快速取流。

## 1. 驱动与节点

`load_modules.sh` 完整输出（日志 13、22）显示：

```text
HBN 模块: 0 个已加载（应为 0）
mops: ion
og02b10 subdev: 4/4 已绑定
isp_service: 运行中 (pid 4611 )
```

加载的相机相关模块（`lsmod`，日志 19/22）：

```text
max96712 / max96717 / og02b10
vid_v4l2
v4l2_cim
v4l_mipicsi
hobot_isp_v4l2
pym_v4l_drv
gdc_v4l_drv
hobot_ynr_v4l2
lpwm_sync             262144  2 max96712,hobot_lpwm
hobot_camsys_adapter   327680  105 v4l_mipicsi,gdc_v4l_drv,hobot_ynr_v4l2,v4l2_cim,vid_v4l2,hobot_isp_v4l2,pym_v4l_drv
```

三个 serdes/sensor 模块解析到 `updates/`：

```text
max96712 -> /lib/modules/6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty/updates/max96712.ko
max96717 -> .../updates/max96717.ko
og02b10  -> .../updates/og02b10.ko
```

`/dev/video0..5` 均存在；`/dev/video0`、`/dev/video1` 无有效采集格式（未使用节点），
四路 OG02B10 对应 `/dev/video2..5`：

```text
Format Video Capture:
	Width/Height      : 1600/1302
	Pixel Format      : 'NV16' (Y/UV 4:2:2)
	Field             : None
	Bytes per Line    : 1600
	Size Image        : 4166400
	Colorspace        : sRGB
```

`media-ctl -p -d /dev/media0` 拓扑（日志 13/14/22）：

```text
entity 570: og02b10 3-0034 -> mipi_host4-0 -> cim4-0 -> vs-video2
entity 568: og02b10 3-0035 -> mipi_host4-1 -> cim4-1 -> vs-video3
entity 566: og02b10 3-0036 -> mipi_host4-2 -> cim4-2 -> vs-video4
entity 564: og02b10 3-0037 -> mipi_host4-3 -> cim4-3 -> vs-video5
```

四路 sensor subdev 侧格式为 `YUYV8_1X16/1600x1301`，V4L2 采集节点为
`1600x1302 NV16`；采集端按后者配置。`find sensor_node og02b10_a@34,vc=0` ...
`og02b10_d@37,vc=3` 在 V4L2 绑定日志中出现（日志 11）。

## 2. GMSL 链路与串行器地址

dmesg（日志 07）确认四条 GMSL link 全部锁定：

```text
max96712 3-0029: phy_type=dphy, phy_speed=2500
max96712 3-0029: gmsl_rate=3Gbps
max96712 3-0029: max96712 init done
max96712 3-0029: max96712 link 0x1 locked, lock time is 0ms
max96712 3-0029: max96712 link 0x2 locked, lock time is 0ms
max96712 3-0029: max96712 link 0x4 locked, lock time is 0ms
max96712 3-0029: max96712 link 0x8 locked, lock time is 0ms
```

四个串行器 `init-addr` 均为 `0x42`，运行地址为各自设备树 reg 地址
`0x40/0x42/0x43/0x44`：

```text
max96717 3-0040: max96717_set_pipe datatype=0x1e, 2lane, pipeZ, sensor_vc0
max96717 3-0042: max96717_set_pipe datatype=0x1e, 2lane, pipeZ, sensor_vc0
max96717 3-0043: max96717_set_pipe datatype=0x1e, 2lane, pipeZ, sensor_vc0
max96717 3-0044: max96717_set_pipe datatype=0x1e, 2lane, pipeZ, sensor_vc0
```

四颗 sensor 均 probe 成功（每次）：

```text
og02b10_probe end, width=1600, height=1301, data_type=0x1e, mfp_flash=-1, mfp_reset=5, mfp_trigger=7
```

## 3. FSYNC 触发

dmesg（日志 10/19）确认触发配置与 backchannel MFP7 下发：

```text
max96712 3-0029: max96712_trigger_cfg set lpwm sync period=33333000ns, duty=10000ns, calculate offset=10us
max96712 3-0029: max96712_trigger_cfg set lpwm trig_src=0, trig_mode=1
max96717 3-0040: max96717_mfp_cfg gpio_index:7, gpio_id:1, GPIO_RX_GMSL mode
max96717 3-0042: max96717_mfp_cfg gpio_index:7, gpio_id:1, GPIO_RX_GMSL mode
max96717 3-0043: max96717_mfp_cfg gpio_index:7, gpio_id:1, GPIO_RX_GMSL mode
max96717 3-0044: max96717_mfp_cfg gpio_index:7, gpio_id:1, GPIO_RX_GMSL mode
max96712 3-0029: max96712_mfp_cfg tx_mode port:0, gpio_index:5,gpio_id:1
max96712 3-0029: max96712_mfp_cfg tx_mode port:1, gpio_index:5,gpio_id:1
max96712 3-0029: max96712_mfp_cfg tx_mode port:2, gpio_index:5,gpio_id:1
max96712 3-0029: max96712_mfp_cfg tx_mode port:3, gpio_index:5,gpio_id:1
max96712 3-0029: max96712_trigger_cfg period(33333000ns) and duty(10000ns) has configed
max96712 3-0029: max96712 force stream on
```

取流开始时四条流全部 `s_stream, enable=1`，停止时四条流全部 `enable=0` 并
`max96712 force stream off`（日志 10）。`max96712_trigger_enable ... need use pwm,
don't disable pwm` 表明使用 LPWM 触发。

本次验证**未测量四路帧时间戳同步精度**；只验证了触发配置与出流开关日志。

## 4. HBN 卸载与 V4L2 加载

### 4.1 重启后的默认状态

安装 DTB/模块后重启，系统默认启动 HBN 栈（日志 04、12）：

- 7 个 HBN 模块在内存：`hobot_isp`、`hobot_cim`、`hobot_mipidbg`、`hobot_mipicsi`、
  `hobot_pym_jplus`、`hobot_gdc`、`hobot_ynr`；
- udev 自动加载 `updates/` 中的 `og02b10`、`max96717`（`max96712` 未自动加载）；
- `3-0034..3-0037` 无驱动绑定（0/4），无 `/dev/video*`，`isp_service` 未运行；
- 预检报 6 项 WARN（checksums 缺失、HBN 运行、V4L2 未加载、subdev 0/4、
  isp_service 未运行、无视频节点），0 FAIL。

### 4.2 `load_modules.sh` 切换

首次执行（日志 13）：

```text
[INFO] 卸载 HBN 相机模块（hobot_isp hobot_cim hobot_mipidbg hobot_mipicsi hobot_pym_jplus hobot_gdc hobot_ynr）
[INFO]   已卸载 hobot_isp
...
[INFO] HBN 模块已全部卸载
[INFO] 卸载 og02b10
[INFO] 卸载 max96717
[INFO] 设置 mops=ion
[INFO] modprobe max96712
[INFO] modprobe max96717
[INFO] modprobe og02b10
[INFO] modprobe v4l_mipicsi
[INFO] modprobe v4l2_cim
[INFO] modprobe hobot_isp_v4l2
[INFO] modprobe pym_v4l_drv
[INFO] modprobe gdc_v4l_drv
[INFO] modprobe hobot_ynr_v4l2
[INFO] modprobe vid_v4l2 scene=0
[INFO] isp_service 已启动
```

`videobuf2-*` 与 `v4l2-mem2mem` 由启动时的 `hobot_camsys_adapter` 依赖预加载，
脚本检测到后跳过。结果：HBN 0 个、`mops=ion`、subdev 4/4、4 个 1600×1302 NV16
视频节点（`/dev/video2..5`）、`isp_service` pid 4611，退出码 0。

### 4.3 幂等性

就绪状态下再次运行 `load_modules.sh`（日志 14）：

```text
[INFO] V4L2 相机栈已就绪，HBN 未加载，跳过切换
[INFO] isp_service 已在运行
```

退出码 0，`isp_service` PID 保持 4611，未重新卸载/加载任何模块。

### 4.4 运行中重载风险（已验证）

首次修复脚本前曾在运行中卸载并重载 V4L2 平台驱动，结果（日志 11）：

```text
sysfs: cannot create duplicate filename '/devices/platform/soc/37c80000.gdc/regdump'
gdc: probe of 37c80000.gdc failed with error -17
vs-video vs-video.0: Entity type for entity ... was not initialized!
[FAIL] 相机未就绪：og02b10 subdev 4/4，1600x1302 NV16 视频节点 0/4
```

恢复方式为 `sudo reboot` 后重新运行 `load_modules.sh`。当前 `load_modules.sh`
在 HBN 未加载时不再卸载已有 V4L2 模块，只补齐缺失模块，并在失败提示中给出重启建议。

## 5. 四路并发取流

### 5.1 缺少格式参数的反例

不指定 `--set-fmt-video` 时（日志 16），四路均报：

```text
VIDIOC_REQBUFS returned -1 (Invalid argument)
```

输出 0 字节；dmesg 有 `vid_queue_setup ... plane0 size0` 与
`vb2_core_reqbufs` WARN。原因是驱动默认打开格式为 32×32、`sizeimage=0`。
因此 `v4l2-ctl` 必须显式设置格式：

```sh
for i in 2 3 4 5; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1600,height=1302,pixelformat=NV16 \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.raw" &
done
wait
```

### 5.2 成功结果（日志 17）

| 节点 | 帧数 | 文件大小（字节） | 文件 MD5 |
|---|---|---|---|
| `/dev/video2` | 30 | 124,992,000 | `cc07434f60f6554f08d6bb1cbdc14ea4` |
| `/dev/video3` | 30 | 124,992,000 | `e5317ef36162d1e737de6d7e53dc56f4` |
| `/dev/video4` | 30 | 124,992,000 | `8dee429b9879ce2e9a579867de506a9a` |
| `/dev/video5` | 30 | 124,992,000 | `64745a32f58454af300949f9a58509ff` |

四路 MD5 互不相同。每帧 1600×1302×2 = 4,166,400 字节，30 帧 = 124,992,000 字节。

首轮 30 帧并发（日志 08）对四路首帧 Y 平面（`1600×1302`，共 2,083,200 字节）统计：

| 节点 | Y 均值 | Y 最小/最大 | 非零字节数 |
|---|---|---|---|
| `/dev/video2` | 100.9 | 0 / 255 | 2,081,351 |
| `/dev/video3` | 103.7 | 0 / 255 | 2,081,570 |
| `/dev/video4` | 98.4 | 0 / 255 | 2,081,300 |
| `/dev/video5` | 95.0 | 0 / 255 | 2,081,512 |

画面非空且四路数据不同。验证中未解析彩色 UV 顺序，也未输出可视化图像文件到仓库。

## 6. 帧率

四路并发各 300 帧（日志 18）：

| 节点 | 采集窗口 (s) | 帧率 |
|---|---|---|
| `/dev/video2` | 10.2167 | 29.36 fps |
| `/dev/video3` | 10.2152 | 29.37 fps |
| `/dev/video4` | 10.2162 | 29.37 fps |
| `/dev/video5` | 10.2160 | 29.37 fps |

四路均完成 300 帧，统计为 29.36–29.37 fps（约 30 fps 档位）。该窗口包含
`v4l2-ctl` 启动/退出开销，未做长时间（数千帧以上）稳定性测试。

重装后快速 2 帧采集（日志 23）四路均返回 0、文件大小 8,332,800 字节：

```text
video2 md5 964be74c11b8f98bc4f7fde6d9a192fb
video3 md5 544ddf54923b789b6263a2837ee8b018
video4 md5 6174397778ddd628dbd2b18eefc87a95
video5 md5 709ddbe8003092cb7c3bbf9d495624ed
```

## 7. 安装、卸载与重装循环

1. **首次安装**（日志 02/03）：`install.sh --check` 返回 0；`install.sh` 返回 0，
   创建 `driver/backup/pre-install/` 与 `driver/backup/20261017_151841/`，安装 3 个
   `.ko` 到 `updates/` 与 DTB，`modinfo -n` 全部指向 `updates/`；系统内核树同名
   模块（`kernel/drivers/media/i2c/max96712.ko`、`max96717.ko`、`og02b10.ko`）
   给出 WARN。
2. **重启加载**（日志 04/05）：重启后为 HBN 默认状态；`load_modules.sh` 成功，四路
   出流。
3. **卸载**（日志 20）：`uninstall.sh` 返回 0，优先使用 `pre-install/`，删除
   `updates/` 下 3 个模块（安装前不存在），恢复 `/boot/hobot/rdk-s100p-v1p0.dtb`，
   `depmod -a`；`updates/` 目录被移除，`modinfo -n` 回到
   `kernel/drivers/media/i2c/` 下的系统模块。重启后回到 HBN 默认状态，无
   `/dev/video*`。
4. **重装**（日志 21）：`install.sh --check` 返回 0；`install.sh` 返回 0，创建
   `driver/backup/20261017_144802/`，3 个模块与 DTB 安装成功，`modinfo -n` 指向
   `updates/`。
5. **重装后重启/加载/取流**（日志 22/23）：`load_modules.sh` 返回 0（HBN 7 个卸载、
   subdev 4/4、isp_service pid 7974），四路 2 帧快速采集全部成功。

DTB 备份说明：验证板首次安装前板端 DTB 已经手工替换为本包同款 DTB，因此
`driver/backup/pre-install/rdk-s100p-v1p0.dtb` 与本包 DTB 相同（MD5
`13a8380535b17f77a43efb032841afe0`），**不是原厂 DTB**。板端保留的 `.orig` 原始 DTB
为 MD5 `5293e3d327db80adeb3cf43259e1ea4a`、SHA256
`c515d72f77e6802feaabb08e38f06254d01b15858f14a5a04052fba4462e26f4`。在干净板卡上
首次安装会把原厂 DTB 存入 `pre-install/`；本验证板的回滚只能恢复到上述同款 DTB，
不能恢复原厂 DTB。

## 8. 预检与只读检查

| 阶段 | 命令 | 结果 | 证据 |
|---|---|---|---|
| 安装前（板端已手工处于 V4L2） | `preflight.sh` | 0 FAIL / 4 WARN（缺 checksums、3 个模块未装） | 日志 01 |
| 安装检查 | `install.sh --check` | 返回 0，写出“检查通过” | 日志 02/21 |
| 重启后加载前 | `preflight.sh` | 0 FAIL / 6 WARN（缺 checksums、HBN 运行、V4L2 未加载、subdev 0/4、isp_service 未运行、无视频节点） | 日志 12 |
| 加载后 | `preflight.sh` | 0 FAIL / 1 WARN（仅缺 checksums）；平台/内核/系统包、模块签名、依赖、安装状态、DTB、运行态设备树、HBN 0、V4L2 已加载、subdev 4/4、mops=ion、isp_service、4 个 NV16 节点、节点未占用均 PASS | 日志 15 |
| 加载后 | `media-ctl -p` / `v4l2-ctl --get-fmt-video` / `lsmod` / dmesg | 见第 1–4 节 | 日志 13/14/19/22 |

最终交付包（含 `checksums.txt` 与全部文档）在板端复检（日志 24）：
`sha256sum -c checksums.txt` 全部 `OK`，`preflight.sh` 输出
`预检通过: 0 项 FAIL, 0 项 WARN`，`install.sh --check` 返回 0。

## 9. 设备树、已知现象与板级问题

### 9.1 DTB 对比

- 交付 DTB：153,689 字节，SHA256 `4b481cd9de6b35a798e014e10259b043ab1ab3b846f5cd719ea8e346944a096b`，
  MD5 `13a8380535b17f77a43efb032841afe0`。
- 板端原始 `.orig` DTB：153,446 字节，SHA256 `c515d72f77e6802feaabb08e38f06254d01b15858f14a5a04052fba4462e26f4`，
  MD5 `5293e3d327db80adeb3cf43259e1ea4a`。
- 反编译语义比较：新增 MAX96712/4×MAX96717/4×OG02B10 相机节点；禁用 I2C0
  的 `tpt2955xa@20/@24/@27` 与 `hdmi-bridge@2b`；删除 I2C0 `pinctrl-1`；删除
  `poc_en-gpios`。**以太网/MDIO 节点无修改**。

### 9.2 偶发 eth0 SGMII 启动失败

验证期间 4 次重启中有 2 次出现：

```text
[~11.6–11.7s] serdes phy rx link up fail
hobot_gmac 330f0000.ethernet eth0: eth_mac_config, sgmii config failed
[~14.75–14.82s] Link is Up - 1Gbps/Full
```

此时 eth0 显示 UP 且有 IP，但无数据、SSH 不通。通过串口执行：

```sh
sudo ip link set eth0 down
sleep 1
sudo ip link set eth0 up
```

约 1.9 秒后 link up 且网络恢复（无 sgmii 报错）。另 2 次重启未出现该失败。
DTB 未修改以太网节点，判断为板级 `hobot_gmac`/SGMII 启动竞争；生产使用建议保留
串口恢复手段。不要用刚启动后的短时 ping 成功判断网络可用。

### 9.3 开机 `og02b10_init parse dt failed`

重启后 HBN 模式下 dmesg 出现（日志 23，约 22.9–23.1 s）：

```text
og02b10 3-0035: og02b10_init parse dt failed
og02b10 3-0037: og02b10_init parse dt failed
og02b10 3-0034: og02b10_init parse dt failed
og02b10 3-0036: og02b10_init parse dt failed
```

这是 udev 在 HBN 设备树上下文自动加载 `updates/` 中 `og02b10` 造成的预期噪声；
运行 `load_modules.sh` 后 V4L2 栈重新 probe，四条链路和四路节点均正常。

### 9.4 `/dev/video0`、`/dev/video1`

加载后也存在这两个节点，但它们是未使用的 `cim0`/`cim1` 节点，没有 1600×1302 NV16
格式；采集应使用 `/dev/video2..5`，映射以 `media-ctl` 为准。

## 10. 发布二进制与交付包校验范围

上板安装、加载和取流使用的模块/DTB 与本包交付文件逐字节一致（SHA256 见
[docs/VERSION.md](VERSION.md)）。主机检查结果：

- 三个 `.ko` 无 `.debug_*` 段；`readelf -S` 仅见 `.text`/`.data`/`.rodata`/
  `.modinfo` 等常规段；
- `strings` 未发现主机用户目录或构建机路径；
- `modinfo` 显示 vermagic 构建号一致、`sig_id: PKCS#7`、`sig_key` 为 D-Robotics
  厂商密钥；`max96712.ko` 依赖 `lpwm_sync`；
- 包内无源码、内部头文件、测试、构建脚本、调试符号、客户数据、板端密码或本机路径；
- 交付包仅含 `README.md`、`driver/README.md`、`docs/VERSION.md`、
  `docs/VERIFICATION.md`、`checksums.txt`、`.gitignore`、4 个脚本、3 个 `.ko` 和
  1 个 `.dtb`；
- `checksums.txt` 覆盖除自身外所有文件（含 `.gitignore`），主机的 `sha256sum -c`
  与板端复检均通过（板端最终包复检见日志 24）；4 个脚本通过 `bash -n` 语法检查。

板上只读复检可在包目录执行：

```sh
sha256sum -c checksums.txt
./preflight.sh
sudo ./driver/install.sh --check
```
