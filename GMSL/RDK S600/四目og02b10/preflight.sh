#!/usr/bin/env bash
# 四目 OG02B10 驱动包预检（RDK S600，只读，不修改系统）。
#
# 用法:
#   ./preflight.sh           普通预检，WARN 不影响退出码
#   ./preflight.sh --strict  WARN 也视为失败
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_DIR="$SCRIPT_DIR"

KVER_EXPECTED="6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty"
MODULE_BUILD_ID="6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty"
SIG_KEY="43:93:63:7B:88:0A:BA:EB:F6:F5:17:51:A9:35:51:9A:09:85:4C:47"
BOARD_MODEL="D-Robotics RDK S600 MCB V0p2"
DTB_NAME="rdk-s600-mcb-v0p2.dtb"
KOS=(max96712 max96717 og02b10)
REQUIRED_MODULES=(
    lpwm_sync
    hobot_camsys_adapter
    vid_v4l2
    v4l_mipicsi
    v4l2_cim
    hobot_isp_v4l2
    pym_v4l_drv
    gdc_v4l_drv
    hobot_ynr_v4l2
    videobuf2-common
    videobuf2-v4l2
    videobuf2-memops
    videobuf2-dma-contig
    v4l2-mem2mem
)
HBN_MODULES=(
    hobot_isp
    hobot_cim
    hobot_mipidbg
    hobot_mipicsi
    hobot_pym_jplus
    hobot_gdc
    hobot_ynr
)
V4L2_ACTIVE_MODULES=(
    vid_v4l2
    v4l_mipicsi
    v4l2_cim
    hobot_isp_v4l2
    pym_v4l_drv
    gdc_v4l_drv
    hobot_ynr_v4l2
)
SENSOR_DEVS=(0-0011 0-0012 0-0013 0-0014)

KVER="$(uname -r)"
MODDIR="/lib/modules/${KVER}/updates"
DTB_PATH="/boot/hobot/${DTB_NAME}"
DT_BASE="/proc/device-tree/soc/i2c@34840000"

FAILED=0
WARNED=0
STRICT=0
for arg in "$@"; do
    case "$arg" in
        --strict) STRICT=1 ;;
        -h|--help)
            echo "用法: $0 [--strict]"
            exit 0
            ;;
        *)
            echo "未知参数: $arg" >&2
            exit 2
            ;;
    esac
done

pass() { echo "  [PASS] $*"; }
warn() {
    echo "  [WARN] $*"
    WARNED=$((WARNED + 1))
}
fail() {
    echo "  [FAIL] $*"
    FAILED=$((FAILED + 1))
}

module_loaded() {
    local name="${1//-/_}"
    lsmod 2>/dev/null | awk '{print $1}' | grep -qx "$name"
}

count_bound_sensors() {
    local dev n=0 drv
    for dev in "${SENSOR_DEVS[@]}"; do
        if [ -e "/sys/bus/i2c/devices/${dev}/driver" ]; then
            drv="$(basename "$(readlink -f "/sys/bus/i2c/devices/${dev}/driver" 2>/dev/null)")"
            [ "$drv" = "og02b10" ] && n=$((n + 1))
        fi
    done
    echo "$n"
}

dt_prop_hex() {
    od -An -tx1 "$1" 2>/dev/null | tr -d ' \n'
}

echo "=== 平台 ==="
if [ "$(uname -m)" = "aarch64" ]; then
    pass "架构 aarch64"
else
    fail "架构不是 aarch64（当前 $(uname -m)）"
fi

MODEL="$(tr -d '\0' < /proc/device-tree/model 2>/dev/null | sed 's/[[:space:]]*$//' || true)"
if [ "$MODEL" = "$BOARD_MODEL" ]; then
    pass "板型匹配: $MODEL"
else
    fail "板型不匹配: '${MODEL:-未知}' != '$BOARD_MODEL'"
fi

if [ "$KVER" = "$KVER_EXPECTED" ]; then
    pass "内核 $KVER_EXPECTED"
else
    fail "内核 $KVER != $KVER_EXPECTED"
fi

if [ -r /etc/os-release ]; then
    . /etc/os-release
    if [ "${VERSION_ID:-}" = "24.04" ]; then
        pass "系统 Ubuntu ${VERSION_ID}"
    else
        warn "系统为 ${PRETTY_NAME:-未知}，验证环境为 Ubuntu 24.04"
    fi
fi

for pkg in hobot-camera hobot-configs hobot-multimedia; do
    ver="$(dpkg-query -W -f='${Version}' "$pkg" 2>/dev/null || true)"
    if [ -z "$ver" ]; then
        fail "缺少系统包 $pkg"
    elif [[ "$ver" == 5.0.1-* ]]; then
        pass "$pkg $ver"
    else
        warn "$pkg 版本为 $ver（验证环境为 5.0.1-*）"
    fi
done

echo
echo "=== 包文件 ==="
for ko in "${KOS[@]}"; do
    if [ -f "$PKG_DIR/driver/ko/${ko}.ko" ]; then
        pass "存在 driver/ko/${ko}.ko"
    else
        fail "缺少 driver/ko/${ko}.ko"
    fi
done
if [ -f "$PKG_DIR/driver/dtb/$DTB_NAME" ]; then
    pass "存在 driver/dtb/$DTB_NAME"
else
    fail "缺少 driver/dtb/$DTB_NAME"
fi
for script in preflight.sh driver/install.sh driver/load_modules.sh driver/uninstall.sh; do
    if [ -x "$PKG_DIR/$script" ]; then
        pass "存在可执行 $script"
    elif [ -f "$PKG_DIR/$script" ]; then
        warn "$script 存在但无执行权限"
    else
        fail "缺少 $script"
    fi
done
if [ -f "$PKG_DIR/checksums.txt" ]; then
    if (cd "$PKG_DIR" && sha256sum -c checksums.txt >/dev/null 2>&1); then
        pass "checksums.txt 全量校验通过"
    else
        fail "checksums.txt 校验失败（包文件损坏或被修改）"
    fi
else
    warn "缺少 checksums.txt，跳过整包校验"
fi

echo
echo "=== 内核模块绑定 ==="
if command -v modinfo >/dev/null 2>&1; then
    for ko in "${KOS[@]}"; do
        f="$PKG_DIR/driver/ko/${ko}.ko"
        [ -f "$f" ] || continue
        vm="$(modinfo -F vermagic "$f" 2>/dev/null || true)"
        case "$vm" in
            "$MODULE_BUILD_ID "*) pass "${ko}.ko vermagic 构建号匹配" ;;
            "") fail "无法读取 ${ko}.ko vermagic" ;;
            *) fail "${ko}.ko vermagic 不匹配: $vm" ;;
        esac

        sig_id="$(modinfo -F sig_id "$f" 2>/dev/null || true)"
        sig_key="$(modinfo -F sig_key "$f" 2>/dev/null | tr 'a-f' 'A-F' || true)"
        if [ "$sig_id" = "PKCS#7" ] && [ "$sig_key" = "$SIG_KEY" ]; then
            pass "${ko}.ko 带 D-Robotics 厂商 PKCS#7 签名"
        else
            fail "${ko}.ko 签名异常（sig_id='${sig_id:-无}'，sig_key='${sig_key:-无}'）"
        fi
    done

    deps="$(modinfo -F depends "$PKG_DIR/driver/ko/max96712.ko" 2>/dev/null || true)"
    case ",$deps," in
        *,lpwm_sync,*) pass "max96712.ko 依赖 lpwm_sync" ;;
        *) fail "max96712.ko depends 缺少 lpwm_sync（当前: ${deps:-空}）" ;;
    esac
else
    fail "缺少 modinfo"
fi

echo
echo "=== 依赖模块与工具 ==="
if command -v modinfo >/dev/null 2>&1; then
    for dep in "${REQUIRED_MODULES[@]}"; do
        if modinfo "$dep" >/dev/null 2>&1; then
            pass "依赖 $dep 可用"
        else
            fail "缺少依赖 $dep（应由系统 hobot-camera/hobot-multimedia 提供）"
        fi
    done
else
    fail "缺少 modinfo，无法检查依赖模块"
fi

if command -v isp_service >/dev/null 2>&1 || [ -x /usr/bin/isp_service ]; then
    pass "找到 isp_service"
else
    warn "未找到 isp_service（V4L2 出流可能需要它）"
fi
for tool in depmod v4l2-ctl media-ctl fuser; do
    if command -v "$tool" >/dev/null 2>&1; then
        pass "工具 $tool 可用"
    else
        warn "缺少 $tool（部分检查/验证命令不可用）"
    fi
done

echo
echo "=== 安装状态 ==="
for ko in "${KOS[@]}"; do
    inst="$MODDIR/${ko}.ko"
    src="$PKG_DIR/driver/ko/${ko}.ko"
    [ -f "$src" ] || continue
    if [ -f "$inst" ]; then
        if cmp -s "$inst" "$src"; then
            pass "已安装 $inst（与本包一致）"
        else
            warn "$inst 与本包不一致（旧版本或其他来源）"
        fi
    else
        warn "尚未安装 $inst（运行 sudo driver/install.sh 后生效）"
    fi
done

if [ -f "$DTB_PATH" ]; then
    if [ -f "$PKG_DIR/driver/dtb/$DTB_NAME" ] &&
        cmp -s "$DTB_PATH" "$PKG_DIR/driver/dtb/$DTB_NAME"; then
        pass "$DTB_PATH 与本包一致"
    else
        warn "$DTB_PATH 与本包不一致（尚未安装或使用其他设备树）"
    fi
else
    warn "找不到 $DTB_PATH"
fi

if [ -f /boot/extlinux/extlinux.conf ]; then
    if grep -Eq "(^|[[:space:]])domufdt[[:space:]]+/hobot/${DTB_NAME}([[:space:]]|$)" /boot/extlinux/extlinux.conf; then
        pass "extlinux.conf 含 domufdt /hobot/${DTB_NAME}"
    else
        warn "extlinux.conf 未见 domufdt /hobot/${DTB_NAME} 启动项"
    fi
else
    warn "找不到 /boot/extlinux/extlinux.conf"
fi

echo
echo "=== 运行态设备树 ==="
if [ -d "$DT_BASE" ]; then
    ok=1
    for node in max96712@29 max96717_prim@42 max96717_a@43 max96717_b@44 \
        max96717_c@45 max96717_d@46 og02b10_a@11 og02b10_b@12 og02b10_c@13 og02b10_d@14; do
        [ -d "$DT_BASE/$node" ] || ok=0
    done
    if [ "$ok" -eq 1 ]; then
        pass "运行态设备树包含 MAX96712/MAX96717/4×OG02B10 节点"
    else
        warn "运行态设备树缺少 OG02B10 拓扑节点（尚未安装/重启时属正常）"
    fi

    if [ "$ok" -eq 1 ]; then
        if [ "$(dt_prop_hex "$DT_BASE/max96712@29/phy_speed")" = "000009c4" ]; then
            pass "max96712@29 phy_speed=2500"
        else
            warn "max96712@29 phy_speed 不是 2500"
        fi
        if [ "$(dt_prop_hex "$DT_BASE/max96712@29/trig_src")" = "00000000" ] &&
            [ "$(dt_prop_hex "$DT_BASE/max96712@29/trig_mode")" = "00000001" ] &&
            [ "$(dt_prop_hex "$DT_BASE/max96712@29/soc_trig_pin")" = "00000005" ]; then
            pass "max96712@29 trig_src=0 / trig_mode=1 / soc_trig_pin=5"
        else
            warn "max96712@29 触发属性与预期不一致"
        fi
        pwms="$(dt_prop_hex "$DT_BASE/max96712@29/pwms")"
        case "$pwms" in
            *0000000001fc9f0800004e20)
                pass "max96712@29 pwms 指向 lpwm0 ch0，周期 33333000ns"
                ;;
            *)
                warn "max96712@29 pwms 不是 lpwm0 ch0 33333000ns（当前 ${pwms:-空}）"
                ;;
        esac

        if [ -e "$DT_BASE/max96717_prim@42/is-prim-ser" ] &&
            [ "$(dt_prop_hex "$DT_BASE/max96717_prim@42/rx_index")" = "00000000" ] &&
            [ "$(dt_prop_hex "$DT_BASE/max96717_prim@42/init-addr")" = "00000042" ]; then
            pass "max96717_prim@42 为主串行器节点（is-prim-ser，rx_index=0，init-addr=0x42）"
        else
            warn "max96717_prim@42 不是预期的 is-prim-ser 节点"
        fi

        ser_ok=1
        for pair in "max96717_a@43 00000000" "max96717_b@44 00000001" \
            "max96717_c@45 00000002" "max96717_d@46 00000003"; do
            set -- $pair
            [ -d "$DT_BASE/$1" ] || ser_ok=0
            [ "$(dt_prop_hex "$DT_BASE/$1/link-port")" = "$2" ] || ser_ok=0
            [ "$(dt_prop_hex "$DT_BASE/$1/rx_index")" = "00000000" ] || ser_ok=0
            [ "$(dt_prop_hex "$DT_BASE/$1/init-addr")" = "00000042" ] || ser_ok=0
        done
        if [ "$ser_ok" -eq 1 ]; then
            pass "4×MAX96717 link-port=0..3 / rx_index=0 / init-addr=0x42"
        else
            warn "部分 MAX96717 的 link-port、rx_index 或 init-addr 与预期不一致"
        fi

        sensor_ok=1
        for node in og02b10_a@11 og02b10_b@12 og02b10_c@13 og02b10_d@14; do
            [ "$(dt_prop_hex "$DT_BASE/$node/addr")" = "00000020" ] || sensor_ok=0
            [ "$(dt_prop_hex "$DT_BASE/$node/width")" = "00000640" ] || sensor_ok=0
            [ "$(dt_prop_hex "$DT_BASE/$node/height")" = "00000515" ] || sensor_ok=0
            [ "$(dt_prop_hex "$DT_BASE/$node/data_type")" = "0000001e" ] || sensor_ok=0
            [ "$(dt_prop_hex "$DT_BASE/$node/lane_num")" = "00000002" ] || sensor_ok=0
            [ "$(dt_prop_hex "$DT_BASE/$node/mfp-reset")" = "00000005" ] || sensor_ok=0
            [ "$(dt_prop_hex "$DT_BASE/$node/mfp-trigger")" = "00000007" ] || sensor_ok=0
            [ "$(dt_prop_hex "$DT_BASE/$node/mfp-flash")" = "ffffffff" ] || sensor_ok=0
        done
        if [ "$sensor_ok" -eq 1 ]; then
            pass "4×OG02B10 addr=0x20 / 1600×1301 / 0x1e / 2lane / MFP reset=5 trigger=7 flash=0xffffffff"
        else
            warn "部分 OG02B10 节点属性与预期不一致"
        fi

        csi_ok=1
        for p in 0 1 2 3; do
            [ "$(dt_prop_hex "/proc/device-tree/soc/mipi_host@0x37420000/ports/port@${p}/endpoint/lane-rate")" = "00002710" ] || csi_ok=0
        done
        if [ "$csi_ok" -eq 1 ]; then
            pass "mipi_host0 port0..3 lane-rate=10000"
        else
            warn "mipi_host0 endpoint lane-rate 不是 10000"
        fi

        des1_ok=1
        for node in max96712@29 max96717_prim@42 max96717_a@43 max96717_b@44 \
            max96717_c@45 max96717_d@46 og02b10_a@11 og02b10_b@12 \
            og02b10_c@13 og02b10_d@14; do
            [ "$(dt_prop_hex "/proc/device-tree/soc/i2c@34841000/$node/status")" = "64697361626c656400" ] || des1_ok=0
        done
        if [ "$des1_ok" -eq 1 ]; then
            pass "I2C1 上 des1 相机节点均为 disabled（避免重复探测）"
        else
            warn "I2C1 上 des1 相机节点状态不是全部 disabled"
        fi
    fi
else
    warn "找不到 $DT_BASE（运行态设备树尚未包含 OG02B10 拓扑）"
fi

echo
echo "=== 运行态相机栈（可选） ==="
hbn_loaded=0
for m in "${HBN_MODULES[@]}"; do
    module_loaded "$m" && hbn_loaded=$((hbn_loaded + 1))
done
if [ "$hbn_loaded" -gt 0 ]; then
    warn "系统默认 HBN 相机栈正在运行（${hbn_loaded} 个模块）；重启后执行 load_modules.sh 切换"
else
    pass "HBN 相机栈未加载"
fi

v4l2_loaded=0
for m in "${V4L2_ACTIVE_MODULES[@]}"; do
    module_loaded "$m" && v4l2_loaded=$((v4l2_loaded + 1))
done
if [ "$v4l2_loaded" -eq "${#V4L2_ACTIVE_MODULES[@]}" ]; then
    pass "V4L2 相机模块已加载"
elif [ "$v4l2_loaded" -eq 0 ]; then
    warn "V4L2 相机模块未加载（HBN 模式或尚未执行 load_modules.sh）"
else
    warn "V4L2 相机模块只加载了 ${v4l2_loaded}/${#V4L2_ACTIVE_MODULES[@]}"
fi

bound="$(count_bound_sensors)"
if [ "$bound" -ge 4 ]; then
    pass "og02b10 subdev 已绑定 ${bound}/4（0-0011..0014）"
else
    warn "og02b10 subdev 绑定 ${bound}/4（未执行 load_modules.sh 时属正常）"
fi

if [ -r /sys/module/hobot_camsys_adapter/parameters/mops ]; then
    mops="$(cat /sys/module/hobot_camsys_adapter/parameters/mops)"
    if [ "$mops" = "ion" ]; then
        pass "hobot_camsys_adapter mops=ion"
    else
        warn "hobot_camsys_adapter mops=$mops（期望 ion）"
    fi
fi

if pgrep -x isp_service >/dev/null 2>&1; then
    pass "isp_service 运行中"
else
    warn "isp_service 未运行（load_modules.sh 默认启动；可用 --no-isp-service 跳过）"
fi

if command -v v4l2-ctl >/dev/null 2>&1 && ls /dev/video* >/dev/null 2>&1; then
    matched=""
    for dev in /dev/video*; do
        [ -e "$dev" ] || continue
        fmt="$(v4l2-ctl -d "$dev" --get-fmt-video 2>/dev/null || true)"
        if printf '%s\n' "$fmt" | grep -Eq "Width/Height[[:space:]]*: 1600/1302" &&
            printf '%s\n' "$fmt" | grep -Eq "Pixel Format[[:space:]]*: 'NV16'"; then
            matched="$matched $dev"
        fi
    done
    n=0
    for _ in $matched; do n=$((n + 1)); done
    if [ "$n" -ge 4 ]; then
        pass "1600x1302 NV16 视频节点 ${n} 个:$matched"
        if command -v fuser >/dev/null 2>&1; then
            busy="$(fuser $matched 2>/dev/null || true)"
            if [ -n "$busy" ]; then
                warn "视频节点被占用（PID:$busy），取流前请先释放"
            else
                pass "视频节点未被占用"
            fi
        fi
    elif ls /dev/video* >/dev/null 2>&1; then
        warn "匹配 1600x1302 NV16 的视频节点只有 ${n}/4（未执行 load_modules.sh 时属正常）"
    fi
else
    warn "尚无 /dev/video*（尚未安装/重启时属正常）"
fi

echo
if [ "$FAILED" -gt 0 ]; then
    echo "预检失败: $FAILED 项 FAIL, $WARNED 项 WARN"
    exit 1
fi
if [ "$STRICT" -eq 1 ] && [ "$WARNED" -gt 0 ]; then
    echo "严格模式失败: $WARNED 项 WARN"
    exit 1
fi
echo "预检通过: 0 项 FAIL, $WARNED 项 WARN"
exit 0
