#!/system/bin/sh
# 极早期执行（system_server 起来之前）
# 目的：让 PackageManagerServiceImpl.isCTS() 返回 true。
# 依据（反编译 miui-services.jar / miui-framework.jar）：
#   isCTS() -> AppOpsUtils.isXOptMode()
#          = !SystemProperties.getBoolean("persist.sys.miui_optimization",
#                                          !"1".equals(SystemProperties.get("ro.miui.cts")))
# 这里只置 ro.miui.cts=1，不动 persist.sys.miui_optimization（MIUI 优化保持开启）。

LOG=/data/local/tmp/hyperos_installer_unlock.log
log() { echo "$(date '+%m-%d %H:%M:%S') [post-fs-data] $*" >> "$LOG"; }

RP=""
for p in /data/adb/magisk/resetprop /data/adb/ksu/bin/resetprop /data/adb/ap/bin/resetprop /system/bin/resetprop; do
  [ -x "$p" ] && RP="$p" && break
done

if [ -n "$RP" ]; then
  "$RP" ro.miui.cts 1
  log "resetprop 写入，当前 ro.miui.cts=$(getprop ro.miui.cts)"
else
  setprop ro.miui.cts 1
  log "setprop ro.miui.cts -> $(getprop ro.miui.cts)"
fi

# 兜底：如果环境里 ro.miui.cts 写不进去，日志里能看出来
[ "$(getprop ro.miui.cts)" = "1" ] || log "!! ro.miui.cts 未生效，改用 service.sh 复查"
