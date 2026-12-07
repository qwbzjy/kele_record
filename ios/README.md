# 可乐成长记 · iOS

SwiftUI 原生实现，数据格式与安卓版完全一致：本地 `Documents/data.json` 就是安卓备份里的同一个 `BackupData` 结构，照片存 `Documents/images/`。

## 环境

- macOS 13+，Xcode 15.1（iOS 17.2 SDK）
- 真机需要 iOS 17.x
- 首次运行模拟器前，需要下载 iOS 17.2 Runtime：
  ```bash
  xcodebuild -downloadPlatform iOS
  ```

## 生成工程

工程文件由脚本生成，新增 Swift 文件后重新执行即可：

```bash
python3 ios/tools/gen_project.py
```

## 模拟器构建 / 运行

```bash
xcodebuild -project ios/ColaRecord.xcodeproj \
  -scheme ColaRecord -configuration Debug \
  -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 15' \
  build
```

或者直接用 Xcode 打开 `ios/ColaRecord.xcodeproj`，选择 iPhone 模拟器运行。

## 真机安装（免费签名）

1. Xcode → Settings → Accounts，登录 Apple ID。
2. 选中 ColaRecord target → Signing & Capabilities：
   - Team 选择你的 Personal Team
   - Bundle Identifier 改成唯一值（如 `com.你的名字.colarecord`）
3. iPhone 用数据线连接，解锁并在手机上点「信任此电脑」。
4. iPhone 设置 → 隐私与安全性 → 开发者模式，打开并重启。
5. Xcode 选择你的 iPhone，点 Run。
6. 首次启动若提示“未受信任的开发者”，到 iPhone 设置 → 通用 → VPN与设备管理 里信任你的证书。

免费签名 7 天过期，过期后重新用 Xcode Run 一次即可；同一 Bundle ID 重签不会删除本机数据。

## 数据与云同步

- 备份 zip 与安卓互通：`data.json` + `images/<name>`，可直接互相导入。
- 周边游玩地（`places`）与安卓同表同字段；入口在「我的 → 周边游玩地」，录入外出活动时可一键选用地点。
- 云同步沿用同一套 FastAPI 服务与协议；iPhone 默认也认为自己是主设备，首次上传若云端已有主设备会收到 403 并自动切换为只读。
- 服务器设置、Token、设备 ID 都在「我的 → 云端同步」里。
- `Info.plist` 目前允许明文 HTTP（`NSAllowsArbitraryLoads`），与安卓阶段一致；后续上 HTTPS 后可以去掉。

## 目录

```
ios/
  ColaRecord/
    App/          启动、Tab、全局状态
    Models/       17 个实体、BackupData、日期工具、统计
    Store/        JSON 本地存储、照片、备份 zip 导入导出
    Sync/         设置、HTTP 客户端、上传/恢复服务
    Features/     今日、回顾、资料库、游玩地、药物、我的
    Components/   卡片、表单控件、照片选择与查看
    Support/Zip/  最小 zip 读写 + zlib C 封装
  tools/gen_project.py
```
