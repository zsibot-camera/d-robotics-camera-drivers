#!/usr/bin/env bash
# 卸载系统默认 HBN 相机栈并加载 V4L2 相机栈（D-Robotics RDK S600 MCB V0p2）。
#
# 流程：
#   1. 停止 isp_service；
#   2. 卸载 HBN 模块（hobot_isp/hobot_cim/hobot_mipidbg/hobot_mipicsi/
#      hobot_pym_jplus/hobot_gdc/hobot_ynr），最多重试 3 轮；
#   3. 卸载旧 vid_v4l2 与 og02b10；不卸载 max96717/max96712（RT 内核 remove 会死锁）；
#   4. 设置 hobot_camsys_adapter mops=ion；
#   5. 加载 max96712 -> max96717 -> og02b10，先等待 4 个 i2c 设备全部绑定到 og02b10，
#      再加载 V4L2 子模块与 vid_v4l2 scene=0（vid_v4l2 probe 只做一次 sensor 快照）；
#   6. 等待最多 15 秒，确认 4 个 og02b10 subdev 绑定且 4 个 1600x1302 NV16 视频节点就绪；
#      必要时绑定 mipi_host* 到 v4l-csi；
#   7. 启动 isp_service（可用 --no-isp-service 跳过）。
#
# 若当前已经是就绪的 V4L2 状态，脚本只做检查，不会重复卸载/重载模块。
set -euo pipefail

HBN_MODULES=(
    hobot_isp
    hobot_cim
    hobot_mipidbg
    hobot_mipicsi
    hobot_pym_jplus
    hobot_gdc
    hobot_ynr
)
V4L2_MODULES=(
    videobuf2-common
    videobuf2-v4l2
    videobuf2-memops
    videobuf2-dma-contig
    v4l2-mem2mem
    v4l_mipicsi
    v4l2_cim
    hobot_isp_v4l2
    pym_v4l_drv
    gdc_v4l_drv
    hobot_ynr_v4l2
)
SERDES_MODULES=(max96712 max96717)
SENSOR_MODULE=og02b10
SENSOR_DEVS=(0-0011 0-0012 0-0013 0-0014)
SCENE=0
MOPS=ion
WAIT_SECONDS=15
START_ISP_SERVICE=1

info() { echo "[INFO] $*"; }
warn() { echo "[WARN] $*"; }

dump_diag() {
    echo
    echo "最近相机相关内核日志:"
    dmesg 2>/dev/null |
        grep -Ei 'og02b10|max96717|max96712|v4l2_cim|v4l_mipicsi|vid_v4l2|hobot_mipicsi|mipi_host|isp_service|isp' |
        tail -n 60 || true
    echo
    echo "当前相关模块:"
    lsmod 2>/dev/null |
        grep -E '^(og02b10|max96717|max96712|vid_v4l2|v4l2_cim|v4l_mipicsi|hobot_isp_v4l2|pym_v4l_drv|gdc_v4l_drv|hobot_ynr_v4l2|hobot_isp|hobot_cim|hobot_mipidbg|hobot_mipicsi|hobot_pym_jplus|hobot_gdc|hobot_ynr|hobot_camsys_adapter|lpwm_sync) ' || true
}

fail() {
    echo "[FAIL] $*" >&2
    dump_diag
    exit 1
}

usage() {
    cat <<EOF
用法: sudo $0 [选项]

  --no-isp-service   不启动 isp_service
  -h, --help         显示本帮助
EOF
}

for arg in "$@"; do
    case "$arg" in
        --no-isp-service) START_ISP_SERVICE=0 ;;
        -h|--help) usage; exit 0 ;;
        *) fail "未知参数: $arg（--help 查看用法）" ;;
    esac
done

[ "$(id -u)" -eq 0 ] || fail "请用 sudo 运行"

# lsmod 将模块名中的连字符显示为下划线（如 videobuf2-common -> videobuf2_common）。
module_loaded() {
    local name="${1//-/_}"
    lsmod | awk '{print $1}' | grep -qx "$name"
}

hbn_loaded_count() {
    local m n=0
    for m in "${HBN_MODULES[@]}"; do
        module_loaded "$m" && n=$((n + 1))
    done
    echo "$n"
}

v4l2_stack_loaded() {
    local m
    for m in "${V4L2_MODULES[@]}" vid_v4l2 "${SERDES_MODULES[@]}" "$SENSOR_MODULE"; do
        module_loaded "$m" || return 1
    done
    return 0
}

# 是否已有任意 V4L2/serdes/sensor 模块在内存中（用于判断是否处于部分切换状态）。
v4l2_any_loaded() {
    local m
    module_loaded vid_v4l2 && return 0
    for m in "${V4L2_MODULES[@]}"; do
        module_loaded "$m" && return 0
    done
    for m in "${SERDES_MODULES[@]}" "$SENSOR_MODULE"; do
        module_loaded "$m" && return 0
    done
    return 1
}

count_bound_sensors() {
    local dev n=0 drv
    for dev in "${SENSOR_DEVS[@]}"; do
        if [ -e "/sys/bus/i2c/devices/${dev}/driver" ]; then
            drv="$(basename "$(readlink -f "/sys/bus/i2c/devices/${dev}/driver" 2>/dev/null)")"
            [ "$drv" = "$SENSOR_MODULE" ] && n=$((n + 1))
        fi
    done
    echo "$n"
}

# 输出当前匹配 1600x1302 NV16 的视频节点，每行一个。
matching_video_nodes() {
    local dev fmt
    for dev in /dev/video*; do
        [ -e "$dev" ] || continue
        fmt="$(v4l2-ctl -d "$dev" --get-fmt-video 2>/dev/null || true)"
        if printf '%s\n' "$fmt" |
            grep -Eq "Width/Height[[:space:]]*: 1600/1302" &&
            printf '%s\n' "$fmt" |
            grep -Eq "Pixel Format[[:space:]]*: 'NV16'"; then
            echo "$dev"
        fi
    done
}

video_count() {
    matching_video_nodes | wc -l | tr -d ' '
}

stop_isp_service() {
    if ! pgrep -x isp_service >/dev/null 2>&1; then
        info "isp_service 未运行"
        return 0
    fi
    info "停止 isp_service"
    pkill -x isp_service 2>/dev/null || true
    local i
    for i in $(seq 1 20); do
        pgrep -x isp_service >/dev/null 2>&1 || return 0
        sleep 0.2
    done
    warn "isp_service 未在 4 秒内退出，强制停止"
    pkill -9 -x isp_service 2>/dev/null || true
    sleep 0.3
    if pgrep -x isp_service >/dev/null 2>&1; then
        fail "无法停止 isp_service"
    fi
    return 0
}

unload_hbn_modules() {
    info "卸载 HBN 相机模块（${HBN_MODULES[*]}）"
    local pass m left
    for pass in 1 2 3; do
        left=0
        for m in "${HBN_MODULES[@]}"; do
            if module_loaded "$m"; then
                if rmmod "$m" 2>/dev/null; then
                    info "  已卸载 $m"
                else
                    left=1
                fi
            fi
        done
        [ "$left" -eq 0 ] && break
        sleep 0.3
    done
    for m in "${HBN_MODULES[@]}"; do
        if module_loaded "$m"; then
            fail "HBN 模块仍在内存中: $m（会占用 mipi_host，V4L2 无法绑定）。请先停止占用相机的进程后重试"
        fi
    done
    info "HBN 模块已全部卸载"
}

rmmod_if_loaded() {
    local m="$1"
    if module_loaded "$m"; then
        info "卸载 $m"
        rmmod "$m" || fail "rmmod $m 失败（可能仍被占用）"
    fi
}

# 仅在 HBN 切换路径清理残留 V4L2 模块（重启后通常为空）。
# videobuf2-*/v4l2-mem2mem 是 hobot_camsys_adapter 的依赖，启动时已加载，不在此卸载。
# 注意：不要在运行中卸载后重载 gdc_v4l_drv 等平台驱动，否则平台设备 sysfs
# 残留会导致 probe -17，需要重启恢复。
unload_old_v4l2_stack() {
    local m
    for m in vid_v4l2 hobot_ynr_v4l2 gdc_v4l_drv pym_v4l_drv \
        hobot_isp_v4l2 v4l2_cim v4l_mipicsi; do
        if module_loaded "$m"; then
            rmmod "$m" 2>/dev/null || warn "未能卸载残留模块 $m（继续）"
        fi
    done
}

configure_mops() {
    local sysfs_path="/sys/module/hobot_camsys_adapter/parameters/mops"
    if [ ! -e /sys/module/hobot_camsys_adapter ]; then
        modprobe hobot_camsys_adapter 2>/dev/null || true
    fi
    if [ -w "$sysfs_path" ]; then
        info "设置 mops=$MOPS"
        echo "$MOPS" > "$sysfs_path"
    else
        warn "未找到可写参数 $sysfs_path，跳过 mops 设置"
    fi
}

bind_mipi_hosts_if_needed() {
    local devpath dev drv binder
    binder="/sys/bus/platform/drivers/v4l-csi/bind"
    [ -e "$binder" ] || {
        warn "找不到 $binder，无法手动绑定 mipi_host"
        return 0
    }
    for devpath in /sys/bus/platform/devices/*mipi_host*; do
        [ -e "$devpath" ] || continue
        dev="$(basename "$devpath")"
        drv="$(basename "$(readlink -f "$devpath/driver" 2>/dev/null || echo none)")"
        if [ "$drv" != "v4l-csi" ]; then
            info "绑定 ${dev} -> v4l-csi"
            echo "$dev" > "$binder" 2>/dev/null || warn "绑定 ${dev} 失败"
        fi
    done
}

start_isp_service() {
    if [ "$START_ISP_SERVICE" -eq 0 ]; then
        info "按参数跳过启动 isp_service"
        return 0
    fi
    if pgrep -x isp_service >/dev/null 2>&1; then
        info "isp_service 已在运行"
        return 0
    fi
    local bin
    bin="$(command -v isp_service 2>/dev/null || true)"
    if [ -z "$bin" ] && [ -x /usr/bin/isp_service ]; then
        bin=/usr/bin/isp_service
    fi
    if [ -z "$bin" ] || [ ! -x "$bin" ]; then
        warn "未找到 isp_service，跳过启动"
        return 0
    fi
    info "启动 isp_service（日志 /tmp/isp_service.log）"
    nohup "$bin" </dev/null >/tmp/isp_service.log 2>&1 &
    disown 2>/dev/null || true
    sleep 0.5
    if pgrep -x isp_service >/dev/null 2>&1; then
        info "isp_service 已启动"
    else
        warn "isp_service 启动后未运行，请检查 /tmp/isp_service.log"
    fi
}

wait_for_sensor_bind() {
    local deadline bound
    deadline=$((SECONDS + WAIT_SECONDS))
    while :; do
        bound="$(count_bound_sensors)"
        if [ "$bound" -ge 4 ]; then
            info "$SENSOR_MODULE 已全部绑定 ${bound}/4，继续加载 V4L2 栈"
            return 0
        fi
        [ "$SECONDS" -lt "$deadline" ] || break
        sleep 0.2
    done
    fail "$SENSOR_MODULE 绑定超时：${bound}/4（vid_v4l2 probe 只做一次 sensor 快照，必须等 4 路全部绑定后再加载）"
}

wait_for_camera() {
    local deadline bound
    deadline=$((SECONDS + WAIT_SECONDS))
    bound="$(count_bound_sensors)"

    if [ -z "${HAVE_V4L2_CTL:-}" ]; then
        warn "缺少 v4l2-ctl，仅按 subdev 绑定检查"
        while [ "$SECONDS" -lt "$deadline" ]; do
            bound="$(count_bound_sensors)"
            [ "$bound" -ge 4 ] && break
            sleep 0.5
        done
        [ "$bound" -ge 4 ] || fail "只绑定了 ${bound} 个 og02b10 subdev（需要 4 个）"
        return 0
    fi

    sleep 1
    if [ "$(video_count)" -eq 0 ]; then
        bind_mipi_hosts_if_needed
    fi

    while [ "$SECONDS" -lt "$deadline" ]; do
        bound="$(count_bound_sensors)"
        if [ "$bound" -ge 4 ] && [ "$(video_count)" -ge 4 ]; then
            return 0
        fi
        sleep 0.5
    done

    bound="$(count_bound_sensors)"
    local videos
    videos="$(video_count)"
    echo "[HINT] 若刚刚在运行中卸载/重载过 V4L2 模块，平台设备 sysfs 残留会使 gdc probe -17，" >&2
    echo "[HINT] 运行中重载不可靠；请执行 sudo reboot 后重新运行本脚本。" >&2
    fail "相机未就绪：og02b10 subdev ${bound}/4，1600x1302 NV16 视频节点 ${videos}/4"
}

print_summary() {
    echo
    info "=== 加载的驱动模块 ==="
    local m resolved
    for m in max96712 max96717 og02b10 vid_v4l2 v4l2_cim v4l_mipicsi hobot_isp_v4l2 pym_v4l_drv gdc_v4l_drv hobot_ynr_v4l2; do
        module_loaded "$m" || continue
        resolved="$(modinfo -n "$m" 2>/dev/null || echo unknown)"
        printf '  %-16s %s\n' "$m" "$resolved"
    done

    echo
    info "=== 相机栈状态 ==="
    echo "  HBN 模块: $(hbn_loaded_count) 个已加载（应为 0）"
    if [ -r /sys/module/hobot_camsys_adapter/parameters/mops ]; then
        echo "  mops: $(cat /sys/module/hobot_camsys_adapter/parameters/mops)"
    fi
    echo "  og02b10 subdev: $(count_bound_sensors)/4 已绑定"
    if pgrep -x isp_service >/dev/null 2>&1; then
        echo "  isp_service: 运行中 (pid $(pgrep -x isp_service | tr '\n' ' '))"
    else
        echo "  isp_service: 未运行"
    fi

    echo
    info "=== 视频节点 ==="
    ls -l /dev/video* 2>/dev/null || true

    if [ -z "${HAVE_V4L2_CTL:-}" ]; then
        return 0
    fi

    local dev
    echo
    info "=== 节点格式（1600x1302 NV16）==="
    while IFS= read -r dev; do
        [ -n "$dev" ] || continue
        echo "--- $dev ---"
        v4l2-ctl -d "$dev" --get-fmt-video 2>&1 | sed -n '1,8p'
    done < <(matching_video_nodes)

    if command -v media-ctl >/dev/null 2>&1; then
        echo
        info "=== media-ctl 拓扑（og02b10 -> mipi_host0 -> cim0 -> vs-video）==="
        media-ctl -p -d /dev/media0 2>/dev/null |
            grep -E 'og02b10 0-001[1-4]|mipi_host0-[0-3]|cim0-[0-3]|vs-video[2-5]' || true
    fi
}

if command -v v4l2-ctl >/dev/null 2>&1; then
    HAVE_V4L2_CTL=1
fi

hbn_count="$(hbn_loaded_count)"
bound_now="$(count_bound_sensors)"
if [ "$hbn_count" -eq 0 ] && v4l2_stack_loaded &&
    [ "$bound_now" -ge 4 ] &&
    { [ -z "${HAVE_V4L2_CTL:-}" ] || [ "$(video_count)" -ge 4 ]; }; then
    info "V4L2 相机栈已就绪，HBN 未加载，跳过切换"
    start_isp_service
    print_summary
    exit 0
fi

if [ "$hbn_count" -gt 0 ]; then
    stop_isp_service
    unload_hbn_modules
    unload_old_v4l2_stack
    rmmod_if_loaded "$SENSOR_MODULE"
    # 禁止运行中 rmmod max96717/max96712：本内核 RT 锁下 remove 路径的
    # i2c_unregister_device(client) 会触发 rtmutex deadlock 并卡死进程。
    # udev 可能在启动时已自动加载 max96717，直接复用即可；缺少 max96712 时
    # 下方加载循环会补 modprobe。
    info "保留已加载的 serdes 模块（运行中不卸载 max96717/max96712）"
elif v4l2_any_loaded; then
    info "检测到 V4L2 相机模块已部分/全部加载且 HBN 未加载，只补齐缺失模块，不重载已有模块"
fi
configure_mops

info "加载 serdes 与 sensor 模块"
for m in "${SERDES_MODULES[@]}"; do
    if module_loaded "$m"; then
        info "$m 已加载，跳过"
    else
        info "modprobe $m"
        modprobe "$m" || fail "modprobe $m 失败"
    fi
done
if module_loaded "$SENSOR_MODULE"; then
    info "$SENSOR_MODULE 已加载，跳过"
else
    info "modprobe $SENSOR_MODULE"
    modprobe "$SENSOR_MODULE" || fail "modprobe $SENSOR_MODULE 失败"
fi
wait_for_sensor_bind

info "加载 V4L2 相机模块"
for m in "${V4L2_MODULES[@]}"; do
    if module_loaded "$m"; then
        info "$m 已加载，跳过"
    else
        info "modprobe $m"
        modprobe "$m" || fail "modprobe $m 失败"
    fi
done
if module_loaded vid_v4l2; then
    info "vid_v4l2 已加载，跳过"
else
    info "modprobe vid_v4l2 scene=${SCENE}"
    modprobe vid_v4l2 "scene=${SCENE}" || fail "modprobe vid_v4l2 scene=${SCENE} 失败"
fi

wait_for_camera
start_isp_service
print_summary

echo
info "四路 OG02B10 V4L2 相机栈已就绪。"
info "节点与物理链路对应关系以 media-ctl -p 为准，不要按 /dev/videoN 编号假定相机字母。"
info "每次系统重启后需重新执行本脚本（若系统默认启动 HBN 相机栈）。"
