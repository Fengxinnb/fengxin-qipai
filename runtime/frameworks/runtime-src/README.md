# iOS 原生工程（Creator 2.4.11 模板）

- `Classes/` —— `AppDelegate.cpp` / `NativeConfig.h`（Creator 官方 iOS 模板，未改动）
- `proj.ios_mac/HelloJavascript.xcodeproj` —— Xcode 工程；只使用 **HelloJavascript-mobile** 目标
- `proj.ios_mac/ios/` —— Info.plist（已改：BundleID=com.fengxin.qipai、显示名=封心棋牌、图标已替换为原版 1024 图标）
- `proj.ios_mac/ios/UserConfigIOS.*.xcconfig` —— 引入 `../../cocos2d-x/cocos/platform/ios/CCModuleConfigIOS.*.xcconfig`

`cocos2d-x/`（918MB 引擎）不在此目录，由 `scripts/fetch-engine.sh` 从 Creator 2.4.11 安装包提取。
Xcode 工程通过相对路径 `$(SRCROOT)/../../cocos2d-x` 引用它，所以运行 `fetch-engine.sh` 前不要打开工程编译。
