#!/usr/bin/env bash
# 四目 OG02B10 驱动安装脚本（D-Robotics RDK S600 MCB V0p2）
#
# 安装内容：
#   - max96712.ko / max96717.ko / og02b10.ko
#       -> /lib/modules/$(uname -r)/updates/
#   - rdk-s600-mcb-v0p2.dtb -> /boot/hobot/rdk-s600-mcb-v0p2.dtb
#   - 执行 depmod -a
#
# 本脚本不会加载/卸载任何模块，也不会修改 extlinux.conf。
# 安装 DTB 后必须重启；重启后运行 load_modules.sh 卸载系统默认 HBN 相机栈并
# 加载 V4L2 相机栈。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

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

KVER="$(uname -r)"
MODDIR="/lib/modules/${KVER}/updates"
DTB_PATH="/boot/hobot/${DTB_NAME}"

CHECK_ONLY=0
FORCE=0
INSTALL_DTB=1
BACKUP_ROOT="$SCRIPT_DIR/backup"
PRE_INSTALL_DIR="$BACKUP_ROOT/pre-install"
BACKUP_DIR=""

info() { echo "[INFO] $*"; }
warn() { echo "[WARN] $*"; }
fail() { echo "[FAIL] $*" >&2; exit 1; }

usage() {
    cat <<EOF
用法: sudo $0 [选项]

  --check         只做环境、文件和依赖检查，不安装
  --force         跳过板型/内核版本检查（不推荐；模块只绑定本包目标内核）
  --no-dtb        只安装模块，不安装/覆盖 /boot/hobot/${DTB_NAME}
                  （适用于已自行编译并安装匹配 OG02B10 设备树的板子）
  -h, --help      显示本帮助
EOF
}

for arg in "$@"; do
    case "$arg" in
        --check) CHECK_ONLY=1 ;;
        --force) FORCE=1 ;;
        --no-dtb) INSTALL_DTB=0 ;;
        -h|--help) usage; exit 0 ;;
        *) fail "未知参数: $arg（--help 查看用法）" ;;
    esac
done

require_root() {
    [ "$(id -u)" -eq 0 ] || fail "请用 sudo 运行"
}

check_files() {
    local ko
    for ko in "${KOS[@]}"; do
        [ -f "$SCRIPT_DIR/ko/${ko}.ko" ] || fail "缺少 driver/ko/${ko}.ko"
    done
    [ -f "$SCRIPT_DIR/dtb/${DTB_NAME}" ] || fail "缺少 driver/dtb/${DTB_NAME}"
    command -v depmod >/dev/null 2>&1 || fail "缺少 depmod"
    command -v modinfo >/dev/null 2>&1 || fail "缺少 modinfo"
    command -v modprobe >/dev/null 2>&1 || fail "缺少 modprobe"
}

check_platform() {
    [ "$(uname -m)" = "aarch64" ] || fail "本包只支持 aarch64（当前 $(uname -m)）"

    local model
    model="$(tr -d '\0' < /proc/device-tree/model 2>/dev/null | sed 's/[[:space:]]*$//' || true)"
    if [ "$model" = "$BOARD_MODEL" ]; then
        info "板型匹配: $model"
    elif [ "$FORCE" -eq 1 ]; then
        warn "--force：板型为 '${model:-未知}'，不是 '${BOARD_MODEL}'"
    else
        fail "板型不匹配：当前 '${model:-未知}'，需要 '${BOARD_MODEL}'（确认后可用 --force）"
    fi

    if [ "$KVER" = "$KVER_EXPECTED" ]; then
        info "内核匹配: $KVER"
    elif [ "$FORCE" -eq 1 ]; then
        warn "--force：内核为 $KVER，不是 ${KVER_EXPECTED}"
    else
        fail "内核不匹配：当前 ${KVER}，需要 ${KVER_EXPECTED}（确认后可用 --force）"
    fi
}

check_module_binding() {
    local ko f vm sig_id sig_key deps
    for ko in "${KOS[@]}"; do
        f="$SCRIPT_DIR/ko/${ko}.ko"
        vm="$(modinfo -F vermagic "$f" 2>/dev/null || true)"
        case "$vm" in
            "$MODULE_BUILD_ID "*) ;;
            "") fail "无法读取 ${ko}.ko vermagic" ;;
            *) fail "${ko}.ko vermagic 不匹配: $vm" ;;
        esac

        sig_id="$(modinfo -F sig_id "$f" 2>/dev/null || true)"
        sig_key="$(modinfo -F sig_key "$f" 2>/dev/null | tr 'a-f' 'A-F' || true)"
        [ "$sig_id" = "PKCS#7" ] ||
            fail "${ko}.ko 未带 PKCS#7 签名（内核启用 CONFIG_MODULE_SIG_FORCE，未签名模块无法加载）"
        [ "$sig_key" = "$SIG_KEY" ] ||
            fail "${ko}.ko 签名密钥不匹配: ${sig_key:-无}（需要 D-Robotics 厂商签名密钥）"
    done

    deps="$(modinfo -F depends "$SCRIPT_DIR/ko/max96712.ko" 2>/dev/null || true)"
    case ",$deps," in
        *,lpwm_sync,*) ;;
        *) fail "max96712.ko depends 缺少 lpwm_sync（当前: ${deps:-空}）" ;;
    esac
    info "模块签名与 vermagic 检查通过（构建号 ${MODULE_BUILD_ID}）"
}

check_deps() {
    local dep
    for dep in "${REQUIRED_MODULES[@]}"; do
        modinfo "$dep" >/dev/null 2>&1 ||
            fail "缺少系统模块 ${dep}（应由系统 hobot-camera/hobot-multimedia 提供）"
    done

    if command -v isp_service >/dev/null 2>&1 || [ -x /usr/bin/isp_service ]; then
        info "找到 isp_service"
    else
        warn "未找到 isp_service（hobot-multimedia 应提供；V4L2 出流可能需要它）"
    fi
    command -v v4l2-ctl >/dev/null 2>&1 || warn "未安装 v4l2-ctl，无法自动探测视频节点格式"
    command -v media-ctl >/dev/null 2>&1 || warn "未安装 media-ctl，无法打印 media 拓扑"
}

backup_existing() {
    BACKUP_DIR="$BACKUP_ROOT/$(date +%Y%m%d_%H%M%S)"
    mkdir -p "$BACKUP_DIR"

    local first=0
    if [ ! -e "$PRE_INSTALL_DIR/.snapshot" ]; then
        first=1
        mkdir -p "$PRE_INSTALL_DIR"
    fi

    local ko f
    for ko in "${KOS[@]}"; do
        f="$MODDIR/${ko}.ko"
        if [ -e "$f" ]; then
            cp -a "$f" "$BACKUP_DIR/"
            if [ "$first" -eq 1 ]; then
                cp -a "$f" "$PRE_INSTALL_DIR/"
            fi
        fi
    done

    if [ "$INSTALL_DTB" -eq 1 ] && [ -e "$DTB_PATH" ]; then
        cp -a "$DTB_PATH" "$BACKUP_DIR/"
        if [ "$first" -eq 1 ]; then
            cp -a "$DTB_PATH" "$PRE_INSTALL_DIR/"
        fi
    fi

    if [ "$first" -eq 1 ]; then
        touch "$PRE_INSTALL_DIR/.snapshot"
        info "首次安装前快照: $PRE_INSTALL_DIR"
    fi
    info "本次安装前备份: $BACKUP_DIR"
}

warn_duplicate_modules() {
    local ko p
    for ko in "${KOS[@]}"; do
        while IFS= read -r p; do
            [ -z "$p" ] && continue
            [ "$p" = "$MODDIR/${ko}.ko" ] && continue
            warn "系统自带同名模块 ${p}；updates/ 优先，depmod 后使用新装版本"
        done < <(find "/lib/modules/${KVER}" -name "${ko}.ko" 2>/dev/null || true)
    done
}

install_files() {
    install -d -m 0755 "$MODDIR"
    local ko
    for ko in "${KOS[@]}"; do
        install -m 0644 "$SCRIPT_DIR/ko/${ko}.ko" "$MODDIR/${ko}.ko"
        info "已安装 $MODDIR/${ko}.ko"
    done

    if [ "$INSTALL_DTB" -eq 1 ]; then
        install -m 0644 "$SCRIPT_DIR/dtb/${DTB_NAME}" "$DTB_PATH"
        info "已安装 $DTB_PATH"
    else
        info "--no-dtb：未修改 $DTB_PATH"
    fi

    depmod -a "$KVER"
    info "已执行 depmod -a ${KVER}"

    local resolved
    for ko in "${KOS[@]}"; do
        resolved="$(modinfo -n "$ko" 2>/dev/null || true)"
        if [ "$resolved" = "$MODDIR/${ko}.ko" ]; then
            info "modinfo -n ${ko} -> $resolved"
        else
            fail "depmod 后 ${ko} 解析到 '${resolved:-无}'，而不是 ${MODDIR}/${ko}.ko；请检查 /etc/depmod.d 与 modules.dep"
        fi
    done
}

check_files
check_platform
check_module_binding
check_deps

if [ "$CHECK_ONLY" -eq 1 ]; then
    info "检查通过：平台、文件、模块签名/绑定、系统依赖均满足安装条件"
    info "未做任何修改。执行 sudo $0 进行安装。"
    exit 0
fi

require_root
backup_existing
warn_duplicate_modules
install_files

cat <<EOF

安装完成。DTB 与模块路径需要重启后生效：

  sudo reboot

重启后卸载系统默认 HBN 相机栈并加载 V4L2 相机栈（每次重启后执行）：

  sudo ${SCRIPT_DIR}/load_modules.sh

回滚：

  sudo ${SCRIPT_DIR}/uninstall.sh

注意：
  - 不要同时使用 HBN 与 V4L2 两套相机模块；load_modules.sh 会处理卸载/加载顺序。
  - 不要手工 rmmod 串行器/解串器驱动，不要对 serdes 设备做 sysfs bind/unbind。
  - 若系统已有开机自动加载 V4L2 栈的服务，load_modules.sh 检测到就绪后会跳过切换。
EOF
