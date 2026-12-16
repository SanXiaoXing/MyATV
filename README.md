# MyDouyinATV

独立的 SwiftUI 电视应用。抖音和红果接入在线请求，播放仍待真机验证。人人视频使用本地样例，TVBox 暂未接入订阅解析。完整目标见 [产品需求](docs/requirements.md)。

抖音账号页提供[临时网页登录实验](docs/douyin.md#tvos-27-网页登录实验)。使用非公开 WebKit 接口，仅供个人签名验证。登录状态限当前网页窗口。尚未验证 tvOS 27 兼容性。

## 原生侧栏导航

tvOS 18 及以上使用 SwiftUI 的 [sidebarAdaptable](https://developer.apple.com/documentation/swiftui/tabviewstyle/sidebaradaptable) 样式。系统管理侧栏外观、焦点和收展。tvOS 17 使用 NavigationSplitView 和 List 兼容，分栏布局可能不同。请在目标系统验证从首页进入侧栏、切换平台、打开详情和返回的焦点表现。

## 打开工程

1. 针对用户的 Apple TV，在 Mac 上用包含 [tvOS 27 SDK](https://developer.apple.com/documentation/tvos-release-notes/tvos-27-release-notes) 的 Xcode 27 打开 [MyDouyinATV.xcodeproj](MyDouyinATV.xcodeproj)，选择 MyDouyinATV 和 tvOS 27 模拟器或真机。工程最低部署版本仍为 tvOS 17。
2. 按 ⌘R 启动。真机安装时，在 Signing & Capabilities 中选择自己的 Team，并把示例标识 local.mydouyin.atv 换成可签名的唯一标识。
3. 在「红果短剧」中选一部当前上榜的作品，按标题搜索并加入追剧。重新启动后到「我的」检查记录，再打开详情取消追剧。人人视频示例记录仅在本次运行内保留。

工程使用 Xcode 同步文件夹，自动收录 MyDouyinATV 下的源文件。无需安装 Go 或生成工程。[MyDouyin-main](https://github.com/margbug01/MyDouyin) 只作迁移参考，不参与构建。

## 按功能找代码

以下目录均相对于 [MyDouyinATV](MyDouyinATV/)。

| 功能 | 位置 | 当前职责 |
| --- | --- | --- |
| 启动与导航 | App | 注入追剧状态、左侧七个导航入口、平台数据分发 |
| 数据与状态 | Core/Models、Core/Library | 平台、媒体条目、红果本机追剧、人人视频临时追剧 |
| 推荐首页 | Features/Home | 各平台横排推荐和订阅入口 |
| 抖音 | Features/Douyin | [在线推荐、搜索、作者、扫码、关注、收藏和播放器](docs/douyin.md) |
| 红果短剧 | Features/Hongguo | [官网榜单、选集、追剧、原生试看、正片播放与续看](docs/hongguo.md) |
| 临时网页窗口 | Shared/Web | 抖音登录和红果选集分别使用独立网页会话 |
| 人人视频 | Features/Renren | 剧集、电影和纪录片样例 |
| TVBox | Features/TVBox | 订阅管理占位页 |
| 分类与搜索 | Features/Browse、Features/Search | 当前平台的分类过滤和标题匹配 |
| 作品详情 | Features/Detail | 展示作品，加入或取消追剧 |
| 我的与设置 | Features/Library、Features/Settings | 查看追剧、进入订阅管理、查看版本 |
| 公共组件 | Shared/Components | 主视觉、追剧按钮、卡片、背景渐变和焦点分组 |
| 示例图片 | Artwork | 按作品 ID 命名的本地 JPG，详见[图片来源](docs/artwork.md) |

## 后续接入

平台专属请求和解析代码放在对应平台目录。参考原项目 internal 下的 dy、hg、rr、tvbox 及其测试，优先迁移样例输入和预期输出，再用 Swift 实现处理流程。将 App/Catalog 的静态数据切换为按平台异步加载时，分别处理加载、空结果和失败状态。共享页面只消费统一的媒体模型。

## 参考项目

- [MyDouyin](https://github.com/margbug01/MyDouyin)：平台请求与解析的迁移来源，本地副本为 MyDouyin-main，只作参考不参与构建。
- [tvOSBrowser](https://github.com/jvanakker/tvOSBrowser)：tvOS 网页窗口实现参考，临时网页登录实验（Shared/Web）借鉴其 WKWebView 焦点与手势处理。
