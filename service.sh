#!/system/bin/sh
# 开机后复查：属性是否生效、原生安装器是否可见、APK 打开走的是谁
LOG=/data/local/tmp/hyperos_installer_unlock.log
AOSP=com.android.packageinstaller
MIUI=com.miui.packageinstaller
MIME=application/vnd.android.package-archive

log() { echo "$(date '+%m-%d %H:%M:%S') [service] $*" >> "$LOG"; }
visible() { pm list packages --user 0 2>/dev/null | grep -qx "package:$1"; }
resolver() {
  cmd package resolve-activity --brief -a android.intent.action.VIEW \
    -d "content://media/external/file/1" -t "$MIME" 2>/dev/null | tail -n 1
}

i=0
while [ $i -lt 150 ]; do
  [ "$(getprop sys.boot_completed)" = "1" ] && break
  i=$((i+1))
  sleep 2
done
sleep 6

log "== 检查 =="
log "ro.miui.cts=$(getprop ro.miui.cts)  persist.sys.miui_optimization=$(getprop persist.sys.miui_optimization)"

if [ "$(getprop ro.miui.cts)" != "1" ]; then
  for p in /data/adb/magisk/resetprop /data/adb/ksu/bin/resetprop /data/adb/ap/bin/resetprop; do
    [ -x "$p" ] && "$p" ro.miui.cts 1 && break
  done
  log "补置 ro.miui.cts -> $(getprop ro.miui.cts)"
fi

# isCTS() 为 true 时系统自己会恢复原生安装器；这里再兜一次
if ! visible "$AOSP"; then
  log "原生安装器不可见，手动恢复: $(pm install-existing --user 0 "$AOSP" 2>&1 | tr '\n' ' ')"
fi

log "APK 解析结果: $(resolver)"
log "小米安装器可见: $(visible "$MIUI" && echo yes || echo no)"

# 前 5 分钟复查，若解析仍落到小米安装器说明属性没生效
n=0
while [ $n -lt 5 ]; do
  sleep 60
  n=$((n+1))
  r=$(resolver)
  case "$r" in
    *"$MIUI"*) log "第 $n 次复查仍在小米安装器: $r" ;;
    *) log "第 $n 次复查 OK: $r"; break ;;
  esac
done
log "== 结束 =="
