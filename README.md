# 拾花借记

基于 `shjj-ui.html` 与《拾花借记开发文档》实现的 Flutter 页面原型。项目使用宣纸底、墨账卡、青瓷主色和朱砂状态印章，覆盖核心借还与人情账本流程。

## 已实现页面

- 启动页与游客入口
- 手机号登录、密码 / 验证码模式
- 往来首页、待办与往来筛选
- 借出 / 借入 × 物品 / 金钱四象限速记
- 物品往来支持上传最多 9 张本地图片，按三列展示
- 新增往来支持独立物品选择、联系人选择/新增与归还日期快捷选择
- 物品库搜索、分类筛选与一键借出
- 物品档案支持上传封面图片，不上传图片时可从内置图标中选择
- 往来对象关系簿、联系人头像与独立新增联系人页面
- 借还记录详情、编辑、删除与撤销、借出刻度尺与流转时间线
- 三档体面提醒话术弹层
- 我的页面、账目看板、隐私设置与深色模式

首次运行使用示例账本。登录后，记录、核销状态、联系人、物品和图片会保存到账号云端；本机只保留必要的登录态、离线缓存和故障备份。

本机缓存会串行写入并保留上一版有效备份；主账本损坏时会尝试从备份恢复。游客模式下新增的数据只保留在本次使用中，登录后会迁移到账号云端。

登录态 Token 保存在系统安全存储中。登录用户的账本修改会先写穿到本机缓存，再在后台同步；网络失败时保留本机数据，并在下次启动或修改时继续合并。

## 核心业务能力

- 新增借出 / 借入记录，并校验物品名称或金额。
- 支持已归还、部分归还、人情抵消和转赠。
- 联系人净额、待收待还、在外物品数量自动计算。
- 借出物品同步进入物品库，结案后自动回库或归档。
- 登录后账本在应用重启和跨设备登录时保留。
- 为未结往来安排系统级到期通知，结案后自动取消。

## 品牌图标

项目图标母版位于 `assets/branding/app_icon_master.png`，用于维护和生成平台图标。App 内只打包 512px 的 `assets/branding/app_icon_runtime.png`，避免重复携带母版大图。

## Android 发布构建

Release 构建已启用 R8 代码压缩、资源裁剪和中文资源过滤。构建单 ABI 的 arm64 安装包时，可同时拆分调试符号并移除标识符：

```bash
flutter build apk \
  --release \
  --flavor prod \
  --target-platform android-arm64 \
  --obfuscate \
  --split-debug-info=build/debug-info
```

`build/debug-info` 中的符号文件需要随发布版本归档，用于还原混淆后的崩溃堆栈。

## 支持平台

- Android 手机
- iPhone

项目不提供 iPad、Android 平板、macOS 或 Web 适配。

## 接口配置

默认接口域名为 `https://shjj.makcabxa02y.icu`，统一配置在 `lib/config/app_config.dart`。业务接口客户端位于 `lib/services/api/`。

已接入登录、验证码、用户详情、退出登录、注销账号、系统公共配置与协议正文。借还记录、物品、联系人和图片会按账号作用域同步到用户配置，配置键为 `SHJJ_USER_DATA_V1_<手机号>`。隐私政策和平台注册协议分别读取：

```text
SHJJ_PRIVACY_PROTOC
SHJJ_REGISTER_PROTOC
```

默认应用标识为 `拾花借记`，可通过 `APP_BRAND` 构建参数覆盖。云端是账号账本的长期数据源，本机保存只作为离线缓存。账本修改会防抖上传云端；登录时会合并游客数据和云端快照，删除操作通过墓碑避免重新同步回来。退出账号会清除该账号的本机缓存。

## 应用更新配置

应用启动后读取公共配置键 `APP_BRAND`（默认 `拾花借记`）。平台字段独立配置：

```json
{
  "iosAppVersion": "1.1.0",
  "iosAppDownloadUrl": "https://apps.apple.com/app/id123",
  "iosUpdateType": 2,
  "iosVersionDesc": "iOS 更新说明",
  "androidVersion": "1.1.0",
  "androidAppDownloadUrl": "https://example.com/shjj.apk",
  "androidUpdateType": 2,
  "androidUpdateWay": 2,
  "androidVersionDesc": "Android 更新说明"
}
```

`updateType` 的 `0/1/2` 分别表示关闭、普通更新、强制更新。Android 的 `androidUpdateWay: 2` 使用应用内下载、系统安装并在安装后自动重启；其他值使用浏览器打开下载地址。普通更新支持“稍后更新”并在 24 小时内不再自动提醒。

需要在构建时切换环境，可使用：

```bash
flutter run \
  --dart-define=SHJJ_API_BASE_URL=https://example.com \
  --dart-define=APP_BRAND=拾花借记
```

## 运行

```bash
flutter pub get
flutter run
```

运行静态检查和组件测试：

```bash
flutter analyze
flutter test
```

