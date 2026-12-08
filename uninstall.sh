#!/system/bin/sh
# 模块卸载：ro.miui.cts 不在持久分区，下次开机会自然恢复原值，这里只做收尾。
#
# 注意一个反直觉的现象：模块生效期间，小米安装器会因为 CTS 模式在开机扫描时被跳过，
# pm list packages -u 里都查不到它，但 APK 仍完整留在 /product/priv-app/MIUIPackageInstaller。
# 这种状态下 pm install-existing / pm enable 都会失败，真正的恢复是卸载后重启，由系统重新扫描完成。
# 所以这里只在它确实还在包数据库里时才尝试恢复。
if pm list packages 2>/dev/null | grep -qx "package:com.miui.packageinstaller"; then
  pm install-existing --user 0 com.miui.packageinstaller >/dev/null 2>&1
fi

rm -f /data/local/tmp/hyperos_installer_unlock.log
