# 窗巢 WindowNest

Swift 和 AppKit 编写的 macOS 菜单栏工具。按显示器组合保存窗口位置和大小，支持手动恢复、切换显示器或唤醒后自动恢复。

## 构建 v0.2.1

在安装了 macOS 27.3 或更新 SDK 的 Mac 上，从仓库根目录运行以下命令。构建脚本会更新仓库上一级目录里的 `窗巢.app`，使用本机临时签名。已在 Apple Silicon、macOS 27.3、Swift 6.4.4 环境验证。

```sh
bash build.sh
open ../窗巢.app
```

## 使用

1. 在 macOS 27.3 上，打开目标应用，从小屋菜单的「窗口权限」中选择要授权的应用。勾选表示已授权。旧系统可从该菜单打开系统设置。重新构建后可能需要再次授权。
2. 摆好窗口，点击菜单栏小屋图标，选择「保存当前布局」。同名覆盖前会请求确认，支持撤销最近一次保存或删除。
3. 点击布局名称可手动恢复。为各个显示器组合分别保存布局，再按需开启「切换显示器或唤醒后自动恢复」。首次安装默认关闭，每种组合使用最近选用的布局。

窗口标题、可用的文档地址、屏幕标识和位置保存在本机 UserDefaults。应用只调整已打开的普通窗口，跳过最小化、全屏和无法唯一匹配的窗口。部分应用会限制窗口大小或位置。

保存和恢复仅检查已有权限，不会主动打开系统设置。未授权的应用会被跳过。若旧布局含未运行或未授权的应用，请另存新名称，以保留旧布局。

## 布局与权限测试

```sh
swiftc Layout.swift Tests.swift -o /tmp/WindowNestTests
/tmp/WindowNestTests
swiftc Access.swift AccessTests.swift -o /tmp/WindowNestAccessTests
/tmp/WindowNestAccessTests
```

测试覆盖屏幕组合、跨屏坐标、窗口匹配和旧版布局读取。实际插拔显示器及睡眠唤醒仍需实机验证。
