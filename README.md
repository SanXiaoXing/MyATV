# MyDouyinATV

独立的 SwiftUI 电视应用，包含抖音、红果、人人视频和 TVBox 点播。播放与网页兼容性仍待真机验证。参见[产品需求](docs/requirements.md)和[人人视频与 TVBox 使用说明](docs/vod.md)。

抖音使用 [DouTV 0.2.49](docs/douyin.md)。进入抖音后按返回键打开侧栏，顶部进入账号页，底部「返回 MyATV」退出模块。原生扫码、登录确认和重启恢复已在 Apple TV 4K 上验证。

## 原生侧栏导航

tvOS 18 及以上使用 SwiftUI 的 [sidebarAdaptable](https://developer.apple.com/documentation/swiftui/tabviewstyle/sidebaradaptable) 样式。系统管理主应用侧栏的外观、焦点和收展。抖音全屏使用 DouTV 导航。请在目标系统验证从首页进入侧栏、切换平台、打开详情和返回的焦点表现。

## 打开工程

构建前可在 Mac 的项目根目录运行 `bash scripts/check-macos.sh`。检查范围与尚未实现的功能见[项目检查报告](docs/audit.md)。

1. 针对用户的 Apple TV，在 Mac 上用包含 [tvOS 27 SDK](https://developer.apple.com/documentation/tvos-release-notes/tvos-27-release-notes) 的 Xcode 27 打开 [MyDouyinATV.xcodeproj](MyDouyinATV.xcodeproj)，选择 MyDouyinATV 和 tvOS 27 模拟器或真机。工程最低部署版本为 tvOS 18。
2. 按 ⌘R 启动。真机安装时，在 Signing & Capabilities 中选择自己的 Team，并把示例标识 local.mydouyin.atv 换成可签名的唯一标识。
3. 在「红果短剧」或「人人视频」中选择作品，加入追剧。重新启动后到「我的」检查记录。TVBox 需要先到「设置 → TVBox 订阅管理」添加自己的订阅。

工程使用 Xcode 同步文件夹，自动收录 MyDouyinATV 下的源文件。无需安装 Go 或生成工程。[MyDouyin-main](https://github.com/margbug01/MyDouyin) 只作迁移参考，不参与构建。

## 按功能找代码

以下目录均相对于 [MyDouyinATV](MyDouyinATV/)。

| 功能 | 位置 | 当前职责 |
| --- | --- | --- |
| 启动与导航 | App | 注入追剧状态、左侧七个导航入口、平台数据分发 |
| 数据与状态 | Core/Models、Core/Library | 平台、媒体条目、本机追剧和续看记录 |
| 推荐首页 | Features/Home | 各平台横排推荐和订阅入口 |
| 抖音 | Features/Douyin | [DouTV 模块入口、原生登录、直播和互动](docs/douyin.md) |
| 红果短剧 | Features/Hongguo | [官网榜单、选集、追剧、原生试看、正片播放与续看](docs/hongguo.md) |
| 临时网页窗口 | Shared/Web | 红果选集、人人视频官网会话 |
| 人人视频 | Features/Renren | 官网频道、标题筛选、分集读取 |
| TVBox | Features/TVBox | 订阅管理、CMS 与 T4 站点、分类和搜索 |
| 平台分发 | Features/Browse | 从侧栏进入对应平台 |
| 作品详情与播放 | Features/Detail、Shared/Playback | 人人视频和 TVBox 选集、原生播放、连播和续看 |
| 我的与设置 | Features/Library、Features/Settings | 查看追剧、进入订阅管理、查看版本 |
| 公共组件 | Shared/Components | 主视觉、追剧按钮、卡片、背景渐变和焦点分组 |
| 示例图片 | Artwork | 按作品 ID 命名的本地 JPG，详见[图片来源](docs/artwork.md) |

## 参考项目

- [DouTV](https://github.com/qitiandashengsunwukong/DouTV/tree/2556698cde59520e34b67b95580cf38ff4ead938) 的 tvOS 源码和依赖保存在 Vendor 下。参见 [GPL-3.0](Vendor/DouTV/LICENSE)、[来源声明](Vendor/DouTV/NOTICE) 和 [AppleTVWebViewKit 的 MIT 许可证](Vendor/AppleTVWebViewKit/LICENSE)。

- [MyDouyin](https://github.com/margbug01/MyDouyin)：平台请求与解析的迁移来源，本地副本为 MyDouyin-main，只作参考不参与构建。
- [tvOSBrowser](https://github.com/jvanakker/tvOSBrowser)：tvOS 网页窗口实现参考，红果和人人视频的网页窗口（Shared/Web）借鉴其 WKWebView 焦点与手势处理。
