# HyperOS 原生安装器解锁

KernelSU / Magisk 模块：让打开 APK 的动作交给 AOSP 原生安装器（`com.android.packageinstaller`），而不是小米安装器（`com.miui.packageinstaller`）。

**不修改 `persist.sys.miui_optimization`，MIUI 优化开关保持开启。**

已在 Redmi K30 Pro Zoom（lmipro）/ HyperOS 4（OS4.0.2.0.XJKCNXM）/ Android 17 上实机验证通过。

## 为什么需要这个模块

反编译 `miui-services.jar` 后，`PackageManagerServiceImpl.hookChooseBestActivity` 的字节码是：

```
0077: invoke-static isCTS()
007b: if-eqz v2, 009a          # isCTS()==false 直接跳到 009a
      ... mCurrentPackageInstaller / getRenamedPackage ...
009a: const-string v2, "com.miui.packageinstaller"
009c: invoke-virtual intent.setPackage(v2)
```

含义：**`isCTS()` 为 false 时，系统把 APK 的打开请求无条件改派给小米安装器**，与 intent-filter、优先级、默认应用统统无关。这解释了为什么下面这些做法全部无效：

- 原生安装器在 `query-activities` 里排第一，`resolve-activity` 仍返回小米；
- `pm clear-package-preferred-activities`、`pm suspend`、给第三方 APK 加 `priority=1000` 的 filter 全部无效；
- `pm disable-user` / `pm hide` / `pm uninstall --user 0` 小米安装器，分别报 `Cannot disable system packages` / 需要 `MANAGE_USERS` / `DELETE_FAILED_INTERNAL_ERROR`。

而 `isCTS()` 只是转发：

```java
public static boolean isXOptMode() {
    return !SystemProperties.getBoolean("persist.sys.miui_optimization",
            !"1".equals(SystemProperties.get("ro.miui.cts")));
}
```

因此让它返回 true 只有两条路：`persist.sys.miui_optimization=0`（关 MIUI 优化）或 `ro.miui.cts=1`。本模块走后者：`post-fs-data.sh` 在 system_server 启动前把 `ro.miui.cts` 置 1。

`ro.miui.cts=1` 还有两个连带效果，正好是需要的：`updateDefaultPkgInstallerLocked` 不再把 `com.android.packageinstaller` 置 `installed=false`；`switchPackageInstaller` 会通过 `installExistingPackageAsUser` 把它恢复。

## 一个反直觉的副作用

模块生效期间，**小米安装器会从包数据库里消失**（`pm list packages -u` 也查不到，`dumpsys package` 报 `Unable to find package`），但它的 APK 仍完整留在 `/product/priv-app/MIUIPackageInstaller/MIUIPackageInstaller.apk`——这是 CTS 模式下开机扫描直接跳过了这个小米专有组件，不是模块删除了它。

所以卸载模块后想恢复小米安装器，**靠重启**（系统重新扫描）而不是 `pm install-existing`。两者没有中间态：要么 AOSP 安装器接管，要么小米安装器接管。

## 安装

1. 下载仓库，把根目录的 `module.prop` + 三个 `.sh` 打包成 zip（或直接使用 Release 里的现成 zip），**zip 内文件必须在根，不能套一层文件夹**。
2. 在 KernelSU / Magisk / APatch 管理器里「从本地安装模块」，重启。

## 验证

```bash
adb shell getprop ro.miui.cts
adb shell cmd package resolve-activity --brief -a android.intent.action.VIEW \
  -d content://media/external/file/1 -t application/vnd.android.package-archive
adb shell cat /data/local/tmp/hyperos_installer_unlock.log
```

期望：`ro.miui.cts=1`，解析结果是 `com.android.packageinstaller/.InstallStart`。

想真的弹一次安装界面看看：

```bash
adb shell am start --grant-read-uri-permission -a android.intent.action.VIEW \
  -d content://media/external/downloads/<id> -t application/vnd.android.package-archive
```

注意必须用 `content://` URI——AOSP 安装器只声明了 content scheme，直接传 `file://` 会 `unable to resolve Intent`。

## 回滚

管理器里禁用（或删除）模块并重启。`ro.miui.cts` 不在持久分区，会恢复原值；小米安装器在重新扫描 `/product` 时自动回来。

## 兼容性

- 机制依赖 MIUI/HyperOS 的 `PackageManagerServiceImpl.isCTS()` → `AppOpsUtils.isXOptMode()` 判断链，该实现从 MIUI 12 到 HyperOS 4 一直存在。
- 但**没有在其他机型/版本上实测过**。如果你在别的 HyperOS 上试用，看日志第三行就能判断成没成功，欢迎开 issue 反馈机型和结果。
- 不适用：已关闭 MIUI 优化（`persist.sys.miui_optimization=0`）的系统本来就走原生安装器，不需要这个模块。

## 风险

- `ro.miui.cts=1` 会让系统整体按 CTS 包的行为运行，部分 MIUI 自有逻辑（个别优化开关、广告/推送相关分支）可能跟着变化。它与「关闭 MIUI 优化」不是同一个开关，但作用在同一个判断函数上。
- 模块只改运行时属性，不碰任何分区文件，禁用即恢复。

## 关于原始项目

思路来自 [Howard20181/HyperOS_PM_Free_Choose](https://github.com/Howard20181/HyperOS_PM_Free_Choose)（Xposed 路线，在该机型上因 LSPosed 不注入 system_server 而无法生效）。

本仓库是**独立实现的 Shell 脚本**，不含原项目的任何代码，也不需要 Xposed/LSPosed。
