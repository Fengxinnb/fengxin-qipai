# 封心棋牌 · iOS 出包工程（GitHub Actions 版）

把 **原版 APK 里的 Cocos Creator 2.4.11 运行时**（`assets` / `src` / `jsb-adapter` / 原生 `main.js`）
配上 Creator 自带的 iOS Xcode 工程骨架，得到一份**可以直接在 macOS 上编译、也可以通过 GitHub Actions
自动出 IPA** 的源码工程。

> 说明：Windows 上的 Cocos Creator 2.4.11 **不能生成 iOS 工程**（只能 Android），所以本仓库
> 把 iOS 工程结构预先搭好，编译交给 CI 里的 macOS 机器完成。代码本身一行没改，只是把打包工程补齐。

## 目录结构

```
runtime/
├─ assets/                 # 原版运行时资源（349 文件 / 112.9MB，含 internal/main/resources 三个 bundle）
├─ src/                    # 原版引擎 JS（cocos2d-jsb.js 1.67MB）、settings.js、插件库
├─ jsb-adapter/            # 引擎桥接 JS
├─ main.js                 # 原版启动脚本（含 window.__FX_NATIVE_ORIGIN__ 接口地址）
├─ project.json
├─ ca.pem
├─ res/                    # Xcode 工程引用的空目录（占位）
└─ frameworks/
   ├─ cocos2d-x/           # 918MB 引擎源码，不进 git，CI 自动从 Creator 2.4.11 安装包提取
   └─ runtime-src/
      ├─ Classes/          # AppDelegate.cpp / NativeConfig.h（Creator 模板）
      └─ proj.ios_mac/     # Xcode 工程 HelloJavascript.xcodeproj（mobile 目标）+ Info.plist + 图标
.github/workflows/build-ios.yml   # GitHub Actions：push 后用 macOS runner 出 IPA
scripts/
├─ fetch-engine.sh        # 下载 Creator 2.4.11 并提取 cocos2d-x
├─ install-signing.sh     # 导入 p12 + mobileprovision 到 runner 钥匙串
├─ build-ipa.sh           # 核心：注入版本号/BundleID → xcodebuild → 打包 IPA
└─ make-ota-manifest.sh   # 生成企业/Ad-Hoc OTA 安装用的 manifest.plist
docs/SIGNING.md           # 证书与签名完整指南（必读）
```

## 三种出包方式（按成本从低到高）

| 方式 | 需要什么 | 能装多少台 | 有效期 | 能否上架 |
|---|---|---|---|---|
| ① 未签名 IPA + Windows 自签 | 免费 Apple ID + Sideloadly/AltStore | 自己几台 | 7 天，需重签 | 否 |
| ② 企业签名 IPA（淘宝买） | 企业证书 p12 + 企业描述文件 | 不限（掉签风险） | 3~12 个月不等 | 否 |
| ③ 苹果开发者账号 | 个人/公司账号 $99/年 | Ad-Hoc 100 台/年；TestFlight 1 万台 | 1 年 | TestFlight 可测试，正式上架需审核 |

**本仓库的默认行为**：没配置证书 secrets → 编译**未签名 IPA**（方式①）；
配置了企业证书 secrets → 自动编译**已签名 IPA**（方式②）。详细步骤见 [docs/SIGNING.md](docs/SIGNING.md)。

## 快速开始（GitHub Actions 自动出 IPA）

1. 在 GitHub 新建一个 **Public** 仓库（公开仓库 Actions 免费额度不限；私有仓库每月 2000 分钟，macOS 消耗 ×10）。
2. 把本目录 push 上去（首次 push 约 115MB，之后增量很小）。
3. 打开仓库 **Actions → build-ios → Run workflow**，按需填 `version` / `build_number`，运行。
4. 运行结束在 **Artifacts** 下载：`fengxin-ios-<版本>-<构建号>`（内含 `.ipa` 和 `logs/*.log`）。

不配证书时的产物是 **未签名 IPA**：拷到 Windows，用 [Sideloadly](https://sideloadly.io/)
或 AltStore 登录你的免费 Apple ID 安装即可（7 天有效，重装需重新签）。

### 配置企业证书（方式②）

在仓库 **Settings → Secrets and variables → Actions** 添加以下 Secrets（名称必须一致）：

| Secret 名称 | 内容 |
|---|---|
| `BUILD_CERTIFICATE_BASE64` | 企业证书 `.p12` 的 Base64 |
| `P12_PASSWORD` | 导出 `.p12` 时设置的密码 |
| `PROVISIONING_PROFILE_BASE64` | 企业描述文件 `.mobileprovision` 的 Base64 |
| `PROVISIONING_PROFILE_SPECIFIER` | 描述文件的 Name 或 UUID（install-signing.sh 会打印） |
| `TEAM_ID` | 10 位 Team ID（证书主题里 `OU=` 后面的值） |
| `KEYCHAIN_PASSWORD` | 随便填一个临时密码 |
| `CODE_SIGN_IDENTITY` | 可选，默认自动从钥匙串里找 |

> 证书怎么从淘宝买的"证书"变成可用的 p12 + profile、怎么 Base64，见 [docs/SIGNING.md](docs/SIGNING.md) 第 2 节。

## 在 Mac 上本地编译（可选）

```bash
bash scripts/fetch-engine.sh                # 下载 644MB，提取 918MB 引擎（只需一次）
bash scripts/build-ipa.sh                   # 未签名出包
# 或先导入证书后：BUILD_CERTIFICATE_BASE64=... P12_PASSWORD=... TEAM_ID=... \
#   PROVISIONING_PROFILE_BASE64=... PROVISIONING_PROFILE_SPECIFIER=... bash scripts/build-ipa.sh
```

产物在 `out/`。

## 版本号

- `CFBundleShortVersionString` 默认 `1.0.10`（对齐原 APK versionName）
- `CFBundleVersion` 默认 `11`（对齐原 APK versionCode）
- 每次出包传入新的 `build_number`（GitHub 上 re-run workflow 时填）即可覆盖。

## 已知差异 / 风险

- **Android 专属桥接功能在 iOS 上没有实现**：原 JS 通过 `jsb.reflection` 调用
  `AppActivity` 的剪贴板 / 电量 / 选图 / 设备指纹 / 横竖屏切换等（仅 Android），这些功能在 iOS 端
  会自动走空分支；游戏核心玩法不受影响，后续需要写 iOS 原生桥接才能补齐。
- **企业证书随时可能掉签**：苹果封企业证书是常态，掉签后所有已装设备无法再打开，需要重新签一版
  再让用户到下载页更新（App 内可以做版本检测提示）。
- **不能上架 App Store**：棋牌类游戏上架需要版号 + 特殊资质，本工程不解决上架问题。
- **OpenGL ES 兼容**：引擎基于 OpenGL ES 2.0，iOS 15+ 仍可运行；如遇黑屏，检查 Xcode 日志。
- **构建环境**：工作流跑在 `macos-14`（Xcode 15/16）；若老工程与新版 Xcode 不兼容，把
  `runs-on` 改成 `macos-13`（Xcode 14.3）再试。

## 与"源码还原"的关系

`assets` / `src` 用的是**原版运行时原样拷贝**（不是反编译重写），所以是最保真的基线。
`D:\deepsdeek工作区\封心棋牌\封心棋牌-源码还原\` 里另有一份按模块拆分的 187 个 JS 模块 +
138 个资源文件，用于日后改代码/改 UI 时参考；本工程不需要它。
