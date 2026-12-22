#!/usr/bin/env bash
# 回滚四目 OG02B10 驱动安装（D-Robotics RDK S600 MCB V0p2）。
#
# 优先使用 driver/backup/pre-install/（首次安装前快照）恢复；没有该快照时使用
# 最近一次 driver/backup/<timestamp>/；都没有时删除本包安装到 updates/ 的模块。
# DTB 只有存在备份时才恢复，没有备份时不会删除正在使用的启动 DTB。
# 本脚本不加载/卸载任何模块，不触碰系统自带的 serdes/相机基础模块。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

KVER_EXPECTED="6.1.158-rt58-DR-5.1.0-2609111823-g717514-dirty-gdd0d54-dirty"
DTB_NAME="rdk-s600-mcb-v0p2.dtb"
KOS=(max96712 max96717 og02b10)

MODDIR="/lib/modules/${KVER_EXPECTED}/updates"
DTB_PATH="/boot/hobot/${DTB_NAME}"
BACKUP_ROOT="$SCRIPT_DIR/backup"
PRE_INSTALL_DIR="$BACKUP_ROOT/pre-install"

info() { echo "[INFO] $*"; }
warn() { echo "[WARN] $*"; }
fail() { echo "[FAIL] $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || fail "请用 sudo 运行"

LATEST=""
if [ -f "$PRE_INSTALL_DIR/.snapshot" ]; then
    LATEST="$PRE_INSTALL_DIR"
elif [ -d "$BACKUP_ROOT" ]; then
    LATEST="$(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d \
        ! -name pre-install | sort | tail -n 1 || true)"
fi

if [ -n "$LATEST" ]; then
    info "使用备份恢复: $LATEST"

    local_restore() {
        local name="$1" src="$LATEST/$1" dst="$2"
        if [ -f "$src" ]; then
            install -D -m 0644 "$src" "$dst"
            info "恢复 $dst"
        else
            rm -f "$dst"
            info "删除 $dst（安装前不存在）"
        fi
    }

    for ko in "${KOS[@]}"; do
        local_restore "${ko}.ko" "$MODDIR/${ko}.ko"
    done

    if [ -f "$LATEST/${DTB_NAME}" ]; then
        install -D -m 0644 "$LATEST/${DTB_NAME}" "$DTB_PATH"
        info "恢复 $DTB_PATH"
    else
        warn "备份中没有 ${DTB_NAME}，保留当前 $DTB_PATH（不删除启动 DTB）"
    fi
else
    warn "未找到 install.sh 备份，按默认路径删除模块；如改装过其他版本，请手工核对"
    for ko in "${KOS[@]}"; do
        rm -f "$MODDIR/${ko}.ko"
        info "删除 $MODDIR/${ko}.ko"
    done
    warn "没有 ${DTB_NAME} 的备份，保留当前 $DTB_PATH；如需恢复原厂设备树请从系统镜像重刷"
fi

rmdir "$MODDIR" 2>/dev/null || true
depmod -a "$KVER_EXPECTED"
info "已执行 depmod -a ${KVER_EXPECTED}"

cat <<EOF

回滚完成。重启后生效：

  sudo reboot

注意：本脚本不会 rmmod 任何模块，也不会操作 sysfs bind/unbind。
EOF
