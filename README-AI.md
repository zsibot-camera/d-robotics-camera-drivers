# AI 一键安装指南（D-Robotics RDK S100P 四目 OG02B10）

> **给 AI 助手**：这是本仓库的机器可读入口。按顺序执行；每一步都有“预期输出”。
> 输出不符时停在原地，按第 6 节排障，不要猜、不要跳步、不要自动重启整机。
>
> 硬性禁止：
> - 不要跨平台混用 NVIDIA Jetson、RDK S600、RDK S100P 的包、模块、DTB 或标定；
> - 不要手工 `rmmod`/重载 `max96712`、`max96717`，不要对 serdes 或平台设备做
>   sysfs bind/unbind；不要在运行中卸载/重载 V4L2 平台驱动；
> - 不要同时加载系统默认 HBN 相机栈与 V4L2 相机栈；切换只用
>   `driver/load_modules.sh`；
> - 不要省略采集格式 `--set-fmt-video=width=1600,height=1302,pixelformat=NV16`；
> - 不要用宽泛的 `pkill -f` 杀相机相关进程；用准确 PID、`pkill -x isp_service`
>   或脚本；
> - 不要在日志、命令、脚本、交付包中写入密码、token；
> - 需要 `sudo reboot` 时先告诉用户，让用户确认后再执行；
> - 不要用 `--force` 绕过平台/内核检查；不要用 `--no-dtb` 覆盖/绕过用户已有 DTB，
>   除非用户确认其 DTB 已包含同一套相机拓扑与板级调整；
> - 不要修改 DTB 的 I2C0 / HDMI / POC 节点，不要覆盖用户保存的原厂 DTB 备份。

本仓库面向 **D-Robotics RDK S100P V1P0 + GMSL 四目 OG02B10**。其他平台
（NVIDIA Jetson、RDK S600、RLINK 等）请使用对应仓库/交付包。

> **注意**：本仓库当前通过仓库内目录交付，**尚未创建 GitHub Release**；不使用
> SDK/ZSViewer 下载包，不使用 `delivery-manifest.json`。唯一权威校验文件是驱动
> 包内的 `checksums.txt`。

---

## 1. 先选场景

| 你要做什么 | 目标机 | 用哪个包 |
|---|---|---|
| 在 RDK S100P V1P0 上看四路 OG02B10 彩色出流 | RDK S100P 板端 | 直接 clone 本仓库，按 `GMSL/RDK S100P/四目og02b10/README.md` 安装 |
| 只做预检/核对版本，不写系统 | RDK S100P 板端 | clone 后在驱动包目录运行 `./preflight.sh` 与 `sudo ./driver/install.sh --check` |
| 重启后从 HBN 切到 V4L2 相机栈 | RDK S100P 板端 | `sudo ./driver/load_modules.sh` |
| 回滚到系统默认 HBN 栈 | RDK S100P 板端 | `sudo ./driver/uninstall.sh`，征得用户确认后 `sudo reboot` |
| RDK S600 / RLINK / NVIDIA Jetson | 其他平台 | 本仓库无对应包；停止，不要套用本包 |

仓库地址：<https://github.com/zsibot-camera/d-robotics-camera-drivers>

## 2. 确认目标机

```bash
uname -m
tr -d '\0' < /proc/device-tree/model; echo
uname -r
grep -E '^(PRETTY_NAME|VERSION_ID)=' /etc/os-release
dpkg-query -W -f='${Package} ${Version}\n' \
    hobot-camera hobot-configs hobot-multimedia 2>/dev/null || true
```

预期：

| 检查项 | 预期值 |
|---|---|
| `uname -m` | `aarch64` |
| 板型 | `D-Robotics RDK S100P V1P0` |
| `uname -r` | `6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty` |
| 系统 | Ubuntu 22.04（验证环境 22.04.5 LTS） |
| hobot 包 | `hobot-camera` / `hobot-configs` / `hobot-multimedia` 均为 `4.0.5-*` |

任一项不符时停止，不要继续安装，不要用 `--force` 强行继续。

## 3. 获取并校验

```bash
git clone https://github.com/zsibot-camera/d-robotics-camera-drivers.git
cd "d-robotics-camera-drivers/GMSL/RDK S100P/四目og02b10"
sha256sum -c checksums.txt
```

预期：`checksums.txt` 中每个文件输出一行 `OK`，命令退出码 0。任何一行
`FAILED` 或缺少 `checksums.txt` 时停止，不要安装。

## 4. 安装

### 4.1 环境预检（只读）

```bash
chmod +x preflight.sh driver/install.sh driver/load_modules.sh driver/uninstall.sh
./preflight.sh; echo "PREFLIGHT_RC=$?"
sudo ./driver/install.sh --check; echo "CHECK_RC=$?"
```

预期：

- `preflight.sh` 以 `预检通过: 0 项 FAIL, N 项 WARN` 结束，`PREFLIGHT_RC=0`；
  安装前出现“尚未安装 updates/ 模块”“HBN 正在运行”“V4L2 未加载”
  “尚无 /dev/video*”等 WARN 属正常，不允许有 FAIL；
- `install.sh --check` 输出“检查通过”，`CHECK_RC=0`；输出包含板型匹配、内核匹配、
  “模块签名与 vermagic 检查通过”。

有 FAIL 时停止并按第 6 节处理。

### 4.2 安装驱动与 DTB

```bash
sudo ./driver/install.sh; echo "INSTALL_RC=$?"
```

预期输出包含：

```text
[INFO] 板型匹配: D-Robotics RDK S100P V1P0
[INFO] 内核匹配: 6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty
[INFO] 模块签名与 vermagic 检查通过（构建号 6.1.158-rt58-DR-4.0.5-2610141148-g303a38-dirty-g1a67dd-dirty）
[INFO] 首次安装前快照: .../driver/backup/pre-install
[INFO] 已安装 .../updates/max96712.ko
[INFO] 已安装 .../updates/max96717.ko
[INFO] 已安装 .../updates/og02b10.ko
[INFO] 已安装 /boot/hobot/rdk-s100p-v1p0.dtb
[INFO] modinfo -n max96712 -> .../updates/max96712.ko
[INFO] modinfo -n max96717 -> .../updates/max96717.ko
[INFO] modinfo -n og02b10 -> .../updates/og02b10.ko
```

系统内核树自带同名模块时会打印 `系统自带同名模块 ... updates/ 优先` WARN，
属正常；最终 `modinfo -n` 必须指向 `updates/`。要求 `INSTALL_RC=0`。

### 4.3 重启（先问用户）

```bash
sudo reboot
```

执行前必须先告诉用户“需要重启才能启用新 DTB 和模块”，得到用户确认后再运行。
等待重启完成；若 SSH/网络不通，按第 6 节排查，不要仅凭短时 ping 断定系统未启动，
也不要自动再次重启。

## 5. 连接与验证

### 5.1 卸载 HBN 并加载 V4L2 相机栈（每次重启后执行）

```bash
cd "d-robotics-camera-drivers/GMSL/RDK S100P/四目og02b10"
sudo ./driver/load_modules.sh; echo "LOAD_RC=$?"
```

预期输出包含：

```text
[INFO] 卸载 HBN 相机模块（hobot_isp hobot_cim hobot_mipidbg hobot_mipicsi hobot_pym_jplus hobot_gdc hobot_ynr）
[INFO] HBN 模块已全部卸载
[INFO] 设置 mops=ion
[INFO] modprobe max96712
[INFO] modprobe max96717
[INFO] modprobe og02b10
[INFO] modprobe vid_v4l2 scene=0
  HBN 模块: 0 个已加载（应为 0）
  mops: ion
  og02b10 subdev: 4/4 已绑定
  isp_service: 运行中
[INFO] 四路 OG02B10 V4L2 相机栈已就绪。
```

同时应打印 `/dev/video2..5` 的 `1600/1302`、`NV16`、`Size Image 4166400`，以及
`og02b10 3-0034..3-0037 -> mipi_host4-0..3 -> cim4-0..3 -> vs-video2..5` 拓扑。
要求 `LOAD_RC=0`。

若已经是就绪的 V4L2 状态，脚本输出
`[INFO] V4L2 相机栈已就绪，HBN 未加载，跳过切换` 并返回 0，不得再次重载模块。

### 5.2 只读复检

```bash
./preflight.sh; echo "PREFLIGHT_RC=$?"
sudo ./driver/install.sh --check; echo "CHECK_RC=$?"
```

预期：`preflight.sh` 输出 `预检通过: 0 项 FAIL, 0 项 WARN`（最终交付包含
`checksums.txt`），`PREFLIGHT_RC=0`；`install.sh --check` 返回 0。

### 5.3 四路并发取流

```bash
for i in 2 3 4 5; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1600,height=1302,pixelformat=NV16 \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.raw" &
done
wait
ls -l /tmp/cam*.raw
md5sum /tmp/cam*.raw
```

预期：四个文件均为 124,992,000 字节；四路 MD5 互不相同。若出现
`VIDIOC_REQBUFS returned -1 (Invalid argument)`，说明缺少 `--set-fmt-video`
参数或参数不是 1600×1302 NV16，不要继续。

### 5.4 检查节点映射

```bash
media-ctl -p -d /dev/media0 | grep -E 'og02b10|mipi_host4|cim4-|vs-video'
```

预期：`og02b10 3-0034 -> mipi_host4-0 -> cim4-0 -> vs-video2`（`/dev/video2`）…
`3-0037 -> ... -> vs-video5`（`/dev/video5`）。`/dev/video0/1` 是未使用的
`cim0`/`cim1` 节点，不要采集。

### 5.5 回滚（如用户要求）

```bash
sudo ./driver/uninstall.sh; echo "UNINSTALL_RC=$?"
```

预期输出包含使用 `driver/backup/pre-install/`（或最近时间戳备份）恢复/删除模块与
DTB，`UNINSTALL_RC=0`。然后告诉用户需要重启恢复默认 HBN 相机栈，征得确认后执行
`sudo reboot`。

回滚前检查：如果用户板端安装前已经手工替换过 DTB，`pre-install/` 备份不是原厂
DTB，回滚不能恢复原厂设备树；需要原厂 DTB 时从系统镜像获取。不要删除用户自己的
DTB 备份目录。

## 6. 排障

| 现象 | 处理 |
|---|---|
| 重启后没有 `/dev/video2..5` | 未运行 `sudo ./driver/load_modules.sh`；每次重启都要运行。不要手工 `insmod`/重载 HBN |
| `v4l2-ctl` 报 `VIDIOC_REQBUFS returned -1 (Invalid argument)` | 命令缺少 `--set-fmt-video=width=1600,height=1302,pixelformat=NV16`；驱动默认格式为 32×32、`sizeimage=0` |
| 运行中重载 V4L2 模块后无节点，dmesg 有 `gdc ... failed with error -17` / `duplicate filename .../regdump` | 平台设备 sysfs 残留；不要继续重载，`sudo reboot` 后重跑 `load_modules.sh` |
| `load_modules.sh` 失败，提示 HBN 模块仍在内存 | 停止占用相机的进程后重试；`lsmod \| grep -E '^(hobot_isp\|hobot_cim\|hobot_mipidbg\|hobot_mipicsi\|hobot_pym_jplus\|hobot_gdc\|hobot_ynr) '` 应无输出 |
| `modprobe` 报 `Invalid module format`/签名错误 | 检查 `uname -r`、`modinfo -F vermagic driver/ko/og02b10.ko`、`modinfo -F sig_key driver/ko/og02b10.ko`；不符合要求内核时停止，不要 `--force` |
| 只有部分 OG02B10 节点 | `dmesg \| grep -Ei 'max96712\|max96717\|og02b10' \| tail -n 80` 检查 `link 0x1/0x2/0x4/0x8 locked`；检查供电、同轴线、接插件；不要重载 serdes 或 sysfs bind/unbind |
| 重启后 eth0 链路 Up 但 SSH/路由不通 | 查看 dmesg `hobot_gmac ... sgmii config failed` / `serdes phy rx link up fail`；通过串口执行 `sudo ip link set eth0 down; sleep 1; sudo ip link set eth0 up` 恢复；验证中 4 次重启出现 2 次 |
| 开机 dmesg `og02b10 3-003x: og02b10_init parse dt failed` | HBN 启动阶段 udev 自动加载的预期噪声；运行 `load_modules.sh` 后正常 |
| `/dev/video0/1` 存在但 `--get-fmt-video` 无 1600×1302 NV16 | 未使用的 `cim0`/`cim1` 节点；使用 `/dev/video2..5` |
| `preflight.sh` 有 FAIL | 停止安装/加载，按 FAIL 项修正（平台、内核、系统包、签名、包损坏等）；不要跳过 |

完整排障与证据见包内 `README.md`、`driver/README.md`、`docs/VERIFICATION.md`。

## 7. 版本与兼容

| 项目 | 值 |
|---|---|
| 平台 | D-Robotics RDK S100P V1P0 |
| 系统 | Ubuntu 22.04（验证 22.04.5 LTS） |
| 内核 | `6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty` |
| 系统包 | `hobot-camera` / `hobot-configs` / `hobot-multimedia` 4.0.5-* |
| 模块 vermagic | `6.1.158-rt58-DR-4.0.5-2610141148-g303a38-dirty-g1a67dd-dirty SMP preempt_rt mod_unload aarch64` |
| 模块签名 | PKCS#7，`sig_key 43:93:63:7B:88:0A:BA:EB:F6:F5:17:51:A9:35:51:9A:09:85:4C:47` |
| 模块依赖 | `max96712` 依赖 `lpwm_sync`；`max96717`、`og02b10` 无额外依赖 |
| 交付 DTB | `driver/dtb/rdk-s100p-v1p0.dtb`，SHA256 `4b481cd9de6b35a798e014e10259b043ab1ab3b846f5cd719ea8e346944a096b` |
| 采集格式 | 1600×1302 NV16（Size Image 4,166,400 B/帧） |
| 节点 | `/dev/video2..5`（`/dev/video0/1` 未使用） |

说明：

- 模块构建号与运行内核构建号不同；当前板端依赖 D-Robotics 厂商签名和其内核关闭
  vermagic 严格校验。升级内核/系统包后必须重编并重新上板验证，不能复用旧二进制。
- DTB 是整板 DTB，替换 `/boot/hobot/rdk-s100p-v1p0.dtb`，包含相机节点及 I2C0/HDMI/
  POC 板级调整；目标板有其他自定义修改时先合并再用 `--no-dtb`。
- 每次重启后都要运行 `driver/load_modules.sh`，因为系统默认加载 HBN 栈。
- 详细矩阵：`docs/VERSION.md`；上板验证记录：`docs/VERIFICATION.md`。

## 8. 机器可读清单

```json
{
  "repository": "zsibot-camera/d-robotics-camera-drivers",
  "package_dir": "GMSL/RDK S100P/四目og02b10",
  "readme": "GMSL/RDK S100P/四目og02b10/README.md",
  "driver_readme": "GMSL/RDK S100P/四目og02b10/driver/README.md",
  "version_doc": "GMSL/RDK S100P/四目og02b10/docs/VERSION.md",
  "verification_doc": "GMSL/RDK S100P/四目og02b10/docs/VERIFICATION.md",
  "checksums": "GMSL/RDK S100P/四目og02b10/checksums.txt",
  "platform": "D-Robotics RDK S100P V1P0",
  "board_model": "D-Robotics RDK S100P V1P0",
  "kernel": "6.1.158-rt58-DR-4.0.5-2608111109-g7bb74b-dirty-gd7fa6f-dirty",
  "hobot_packages": "4.0.5-*",
  "camera_topology": "1x MAX96712 + 4x MAX96717 + 4x OG02B10",
  "capture_format": "1600x1302 NV16",
  "nodes": ["/dev/video2", "/dev/video3", "/dev/video4", "/dev/video5"],
  "release_status": "repo-only (no GitHub Release yet)",
  "sha256": {
    "driver/ko/max96712.ko": "c878f629d5757c3bf84abf174b29f54c581540356d717e6a4ee0559573713712",
    "driver/ko/max96717.ko": "cc7f9aad107c1a8dfb1dbd714fd059088154d2a1cecee25b7a07da7ab2528304",
    "driver/ko/og02b10.ko": "f6eb0b15c0c225eae78db5bd051ce72748545ea69e8c07328277f0e2f3699eae",
    "driver/dtb/rdk-s100p-v1p0.dtb": "4b481cd9de6b35a798e014e10259b043ab1ab3b846f5cd719ea8e346944a096b"
  },
  "install_steps": [
    "sha256sum -c checksums.txt",
    "./preflight.sh",
    "sudo ./driver/install.sh --check",
    "sudo ./driver/install.sh",
    "sudo reboot  (ask user first)",
    "sudo ./driver/load_modules.sh",
    "./preflight.sh",
    "v4l2-ctl capture with --set-fmt-video=width=1600,height=1302,pixelformat=NV16"
  ],
  "uninstall_steps": [
    "sudo ./driver/uninstall.sh",
    "sudo reboot  (ask user first)"
  ]
}
```
