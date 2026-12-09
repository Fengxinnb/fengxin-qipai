# iOS 证书与签名指南（Windows 用户版）

本文件解决三件事：
1. 淘宝/苹果官方买的"证书"到底是什么，能装几台、能不能上架；
2. 买到证书后，怎么变成 GitHub Actions 能用的 Secrets（p12 + mobileprovision）；
3. 签名出 IPA 后，怎么让别人在 iPhone 上点一下就能装（OTA）。

---

## 1. 先搞清楚：证书 ≠ 万能钥匙

iOS 的每台手机安装 App，都会被 iOS 校验三件事：

```
IPA 里的 .app 被一个"证书（私钥）"签名
        +
IPA 里内嵌一个"描述文件（provisioning profile）"，声明这个 App 的 BundleID 和"谁能装"
        +
安装时 iPhone 验证：签名有效、描述文件有效、证书与描述文件匹配、设备在允许范围内
```

所以不存在"签好一次、谁都能装、永远不掉"的证书（除非走 App Store/TestFlight 的分发）。
淘宝上常见的几类：

| 淘宝叫法 | 本质 | 能装多少台 | 风险 |
|---|---|---|---|
| **企业签 / 企业证书** | Apple Developer Enterprise Program（$299/年）签出的 In-House 证书 | 不限设备 | 苹果严打违规企业证书，会整批封（掉签）；不能上架 |
| **超级签 / 万能签 / 稳定签** | 平台用"个人开发者账号 + 你的手机 UDID"给你签 | 总数 100 台/账号/年，平台多账号轮换 | 需要用户提供 UDID；账号被封就掉签；隐私（UDID 给平台）；不能上架 |
| **共享/租用开发者账号** | 别人账号里给你加 App | 取决于对方 | 随时被收回；不能上架 |
| **"永久签名"** | 不存在 | - | - |

**你的用途**（自己算分、朋友下载装、不经过 App Store）→ 最合适就两种：
- **企业证书**：一次签好，所有 iPhone 都能装，下载页直接点（掉签就重签一版，再更新下载页）；
- **Ad-Hoc 开发者账号（$99/年，你自己的）**：100 台设备/年，需要收集用户 UDID，一年有效，稳定性好于淘宝企业签。

> 结论：淘宝买可以，但**必须买到 p12 私钥 + 描述文件**（而不是只给"代签服务"），
> 否则 GitHub Actions 没法自己出签名包。

---

## 2. 从淘宝证书到 GitHub Secrets（Windows 操作）

### 2.1 向卖家确认的清单（复制发给卖家）

> 我要自己用 CI 签名，请提供：
> 1. 企业证书的 `.p12` 文件（含私钥，导出时设置的密码告诉我）；
> 2. 对应的描述文件 `.mobileprovision`，且包含 Bundle ID：`com.fengxin.qipai`
>    （如果只有通配符 `*` 的 profile 也行，请说明）；
> 3. 证书的 Team ID（10 位，或告诉我从哪里看）；
> 4. 证书过期时间。

### 2.2 拿到文件后：先验证（Windows）

Windows 上没有钥匙串，可以用 `openssl` + `certutil` 粗验（Git 自带 openssl）：

```powershell
# 1) 看 p12 里有没有私钥、证书主题（会提示输入密码）
openssl pkcs12 -in cert.p12 -info -noout
# 期望看到：MAC verified OK；subject 里 CN=... OU=<TeamID> O=公司名
# 只看证书部分：
openssl pkcs12 -in cert.p12 -clcerts -nokeys -passin pass:密码 | openssl x509 -noout -subject -dates -fingerprint -sha256
```

```powershell
# 2) 看描述文件的 Name / UUID / App ID / 设备数（PowerShell 解 plist）
$bytes = [IO.File]::ReadAllBytes("profile.mobileprovision")
$xml = [Text.Encoding]::UTF8.GetString($bytes)   # 粗略看
# 更稳的方式：装 plistbuddy 不现实，直接把文件发给懂的人或用 mac 看；
# 也可以搜索字符串：
Select-String -Path profile.mobileprovision -Pattern "com.fengxin.qipai","<key>Name</key>","<key>UUID</key>" -Encoding Byte 2>$null
```

最稳的验证方式其实是 **push 到 GitHub 跑一次 Actions**：`install-signing.sh` 会打印
`profile UUID / Name`，`build-ipa.sh` 会打印嵌入的证书身份；构建成功就说明三件套匹配。

### 2.3 生成 Base64 放进 Secrets

Windows PowerShell 一条命令生成（把路径换成你的）：

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("D:\证书\cert.p12")) | Set-Clipboard
[Convert]::ToBase64String([IO.File]::ReadAllBytes("D:\证书\profile.mobileprovision")) | Set-Clipboard
```

> p12 是二进制，Base64 后是一大串（几 KB~几十 KB），直接粘贴到 GitHub Secrets 即可。
> **注意**：`.p12/.mobileprovision 绝对不要提交到仓库**（.gitignore 已排除）。

### 2.4 各 Secret 怎么填

| Secret | 填什么 |
|---|---|
| `BUILD_CERTIFICATE_BASE64` | 上面第一条命令的输出 |
| `P12_PASSWORD` | 卖家给你的 p12 导出密码 |
| `PROVISIONING_PROFILE_BASE64` | 上面第二条命令的输出 |
| `PROVISIONING_PROFILE_SPECIFIER` | 描述文件的 **UUID**（推荐）或 Name；第一次跑 CI 时 `install-signing.sh` 日志里会打印 `profile UUID=... Name=...`，照抄填入再重跑 |
| `TEAM_ID` | 证书 subject 里的 `OU=`（10 位字母数字），或卖家提供 |
| `KEYCHAIN_PASSWORD` | 随意设一个，例如 `Fengxin@2026` |

配置好后：仓库 **Actions → build-ios → Run workflow** → 产物是
`fengxin-qipai-signed-1.0.10-11.ipa`。

### 2.5 如果卖家只给"代签服务"（不给 p12）

替代流程：CI 先出**未签名 IPA**（不配证书 secrets 即可）→ 把 IPA 发给卖家代签 → 卖家返回已签名 IPA。
缺点：每次发版都要人工过一道，不能自动化；且签名后 IPA 的哈希/内容有变化，你需要重新上传下载页。

---

## 3. OTA 安装（让别人下载即装）

已签名 IPA（企业证书/Ad-Hoc）可以走 `itms-services` 协议安装，需要：

1. **HTTPS 服务器**（你自己的域名，如 `https://www.fengxin.fun/ios/`，需要证书！）
2. 放三个文件：
   - `app.ipa`（CI 产物）
   - `manifest.plist`（CI 可自动生成，见下）
   - 一个下载页 `index.html`
3. 用户在 **Safari** 打开下载页（微信/QQ 内置浏览器不行），点"安装"。
4. 装完后 App 图标灰色打不开 → 去 **设置 → 通用 → VPN与设备管理** 信任企业证书（首次必须）。

manifest.plist 用脚本生成：

```bash
OTA_BASE_URL="https://www.fengxin.fun/ios" bash scripts/make-ota-manifest.sh
# 产物 out/manifest.plist
```

下载页模板（`index.html`，检测 iOS/Android 可自己加）：

```html
<!doctype html>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>封心棋牌 下载</title>
<style>body{font-family:-apple-system;background:#111;color:#eee;text-align:center;padding-top:80px}a{display:inline-block;padding:16px 40px;border-radius:12px;background:#c9a227;color:#111;font-size:20px;text-decoration:none}</style>
<h2>封心棋牌</h2>
<p><a href="itms-services://?action=download-manifest&url=https://www.fengxin.fun/ios/manifest.plist">iOS 安装</a></p>
<p style="color:#888;font-size:13px">安装后若提示未受信任：设置 → 通用 → VPN与设备管理 → 信任证书</p>
```

> 注意：`manifest.plist` 的 URL 必须是 **HTTPS 且证书有效**，否则 iOS 不认。
> 如果不想搞服务器，也可以把 IPA 上传到任意网盘/OSS，但 OTA 安装仍要求 manifest 走 HTTPS。

---

## 4. 掉签 / 换证书 / 版本更新

- **掉签表现**：用户点 App 闪退/提示"无法验证 App"。
- **处理**：用新证书重新跑 CI 出一版 IPA → 覆盖下载页的 `app.ipa` + `manifest.plist`（版本号 +1）→ 用户重新下载安装。
  已装 App 的数据（如果存本地沙盒）在新版本覆盖安装时保留；不要卸载旧版。
- **App 内提示**：可在游戏启动时请求你服务器的一个版本接口，提示"有新版本，请重新下载安装"（iOS 未签名/企业包无法像安卓一样自动静默更新）。

---

## 5. 常见报错对照表

| 报错 | 原因 / 处理 |
|---|---|
| `No signing certificate "iPhone Distribution" found` | 证书没导入成功 / p12 密码错；看 `install-signing.sh` 日志里的 `find-identity` 输出 |
| `Provisioning profile "xxx" doesn't include signing certificate "yyy"` | profile 与证书不匹配；换正确 profile 或用卖家提供的配套 profile |
| `No profiles for 'com.fengxin.qipai' were found` | profile 的 App ID 不是这个 BundleID（企业通配符 profile 可以；固定 AppID 的必须匹配） |
| `errSecInternalComponent` | 钥匙串分区列表没设置；确认 `set-key-partition-list` 那行执行了 |
| `The operation couldn't be completed. Unable to log in with account` | 误用了自动签名；确保走 Manual + PROVISIONING_PROFILE_SPECIFIER |
| 构建成功但 `.app` 里没有 `embedded.mobileprovision` | profile specifier 没匹配上；用 UUID 而不是 Name 再试 |
| Xcode 15 报 `IPHONEOS_DEPLOYMENT_TARGET` 过低 | 脚本已固定 `IPHONEOS_DEPLOYMENT_TARGET=12.0`；不要改回 10.0 |
| `error: The armv7 architecture is no longer supported` | 脚本已固定 `ARCHS=arm64` |
| 老工程与新 Xcode 不兼容（语法/链接错误） | 把 workflow 的 `runs-on: macos-14` 改为 `macos-13` |
