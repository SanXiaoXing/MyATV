# MyATV 内置 DouTV

Build 6 使用 [DouTV 0.2.49 / 51](https://github.com/qitiandashengsunwukong/DouTV/tree/2556698cde59520e34b67b95580cf38ff4ead938) 的 tvOS 实现，要求 tvOS 18 或更新版本。旧抖音页面、网络客户端、账号和播放器已移除。

## 使用

- 主侧栏选择「抖音」进入推荐。首页可直接进入推荐、关注、直播、搜索、消息或个人页。「我的」与「设置」中的抖音账号入口也进入该个人页。
- 在推荐流中上下切换作品，按播放键暂停或继续。按遥控器返回键逐层关闭浮窗并打开 DouTV 侧栏。选择底部「返回 MyATV」离开抖音。
- 首次登录选择侧栏顶部的「登录抖音」，在个人页选择登录，用手机抖音扫描电视二维码并确认。如果平台要求额外验证，在电视上完成短信验证。退出账号请使用个人页中的退出登录。
- 原生登录无需手动打开网站。只读内容请求和部分直播功能沿用上游的隐藏 WebKit 组件，使用非公开 tvOS 接口，系统更新可能影响可用性。

## 代码与维护

| 位置 | 用途 |
| --- | --- |
| MyDouyinATV/Features/Douyin/DouTVEntry.swift | 宿主首页和账号入口 |
| Vendor/DouTV/Sources | tvOS 页面、登录、请求、播放器、直播、个人内容库及互动 |
| Vendor/DouTVCore | 上游核心 Swift 包与测试 |
| Vendor/AppleTVWebViewKit | 上游固定的 [MIT 依赖](https://github.com/leeguooooo/AppleTVWebViewKit/tree/a20561cd3a150d98f216fe5955d57c2499f7eab8) |

上游应用入口由 DouTVScreen 代替，宿主保留自己的包名、图标和系统侧栏。TVAppRootView 和 TVRootView 接受初始页面并提供回到宿主的路径，TVAboutScreen 显示所集成的上游版本。未替换宿主全局 URL 缓存，也未放开整个应用的网络传输安全设置。模块沿用上游在本机 UserDefaults 保存会话的方式，不导入旧版钥匙串或 Mac 登录态。

同步时对照上游 project-tv.yml 的 tvOS 源码清单，保留本地适配和许可证。源码见 [GPL-3.0](../Vendor/DouTV/LICENSE) 和 [NOTICE](../Vendor/DouTV/NOTICE)。只在个人设备签名验证，尚未发布。

## 检查

在项目根目录运行 `bash scripts/check-macos.sh`。另外可在 Vendor/DouTV 下运行以下命令，替换为本机可用的 tvOS 模拟器 ID。

```sh
xcodebuild -scheme DouTV -destination "platform=tvOS Simulator,id=$SIMULATOR_ID" -parallel-testing-enabled NO test
```

2026-12-17，使用临时诊断构建在「客厅」Apple TV 4K 第三代观察到二维码图片可解码、手机扫码和确认成功。重启后恢复登录，个人资料与内容库有数据。没有记录登录凭据。未主动发布评论、发送弹幕、点赞、收藏或更改关注。

推荐流真机诊断确认当前视频存在、播放器正在播放且播放进度超过 0.5 秒。最终 Release 已移除诊断启动路径，并在同一台设备上覆盖安装、启动，设备报告 0.1.0（6）。DouTVCore 共 58 项通过，DouTV 模拟器测试 59 项通过、9 项跳过。短信二次验证、全部直播及互动路径仍待逐项验收。
