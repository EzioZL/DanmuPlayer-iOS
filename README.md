# BiliPai iOS（MVP）

一个原生 SwiftUI 的第三方哔哩哔哩 iOS 客户端，界面风格参考安卓 BiliPai 的「原生、纯净、iOS 风格胶囊底栏」，代码全部原创，不复制任何现有项目源码。

因为没有 Mac，本项目设计为 **GitHub 公开仓库 + GitHub Actions macOS 云端编译未签名 IPA + 自签安装** 的工作流：公开仓库使用标准 macOS runner 免费不限量。

## 功能清单

| 功能 | 状态 | 说明 |
| --- | --- | --- |
| 推荐流 | ✅ | WBI 签名请求 `x/web-interface/wbi/index/top/feed/rcmd`，失败自动回退热门 |
| 热门 | ✅ | `x/web-interface/popular`，免登录，下拉刷新 + 触底加载 |
| 搜索 | ✅ | `x/web-interface/search/all/v2`，取视频分组结果 |
| 视频详情 | ✅ | `x/web-interface/view`，标题/UP主/播放点赞投币收藏/简介 |
| 播放 | ✅（有限制） | `x/player/playurl` 取渐进式 MP4（fnval=1），AVPlayer 播放，带 Referer/UA 头 |
| 弹幕 | ✅（简化） | `x/v1/dm/list.so` XML 解析，SwiftUI 滚动弹幕层，可开关 |
| 扫码登录 | ✅（骨架完整） | passport 二维码生成 + 轮询，Cookie 存钥匙串，请求自动带 Cookie |
| 番剧 / 直播 / 动态 / 私信 / 评论 / 下载 | ❌ | MVP 未做，后续迭代 |

## 云端编译步骤

1. 在 GitHub 新建一个**公开**仓库（例如 `bilipai-ios`）。
2. 把本目录所有文件上传到仓库（网页端「Add file → Upload files」即可，注意 `.github/workflows/build.yml` 的路径别丢；网页上传隐藏目录时把整个文件夹拖进去）。
3. 推送到 `main` 分支会自动触发编译；也可以在仓库 **Actions** 页手动点 **Run workflow**。
4. 编译约 5–12 分钟。完成后在该次运行页面底部 **Artifacts** 里下载 `BiliPaiIOS-unsigned-ipa`，解压得到 `BiliPaiIOS-unsigned.ipa`。

本地有 Mac 的话也可以：`brew install xcodegen && xcodegen generate` 后用 Xcode 打开 `BiliPaiIOS.xcodeproj`。

## 自签安装（SideStore / AltStore）

未签名 IPA 不能直接安装，需要用自己的 Apple ID 签名：

- **SideStore**（推荐，无需电脑常开）：按 SideStore 官网教程装好后，在 SideStore 里导入下载的 IPA 即可。免费 Apple ID 签名有效期 7 天，SideStore 可在同一 Wi-Fi 下自动续签。
- **AltStore**：电脑（Windows/macOS）装 AltServer，手机装 AltStore，再导入 IPA 安装；续签需要电脑端在线。

注意：免费 Apple ID 同时最多签 3 个自签 App；签名过期 App 会打不开，续签后数据保留。

## 已知限制

- **清晰度受限**：MVP 用渐进式 MP4 流（fnval=1）让 AVPlayer 直接播放，通常只有 480P/720P。B 站高清是 DASH 音视频分离流，AVPlayer 不能直接播，需要自定义 `AVAssetResourceLoader` 做 HLS 桥接或接入 mpv/VLC 内核，这是后续大版本的事。
- **弹幕是简化实现**：固定 6 条轨道、6 秒滚动，不做防重叠/高级弹幕/弹幕发送；顶部/底部弹幕也按滚动处理。
- **接口随时可能变**：第三方客户端依赖哔哩哔哩公开接口，官方调整后可能出现加载失败，需要改代码跟进（改完推送，云端自动重新编译）。
- **登录态用途有限**：登录后请求会带 Cookie（可能提高清晰度上限），但 MVP 没有做个人中心、收藏、历史等登录后功能。
- **没有 App 图标**：MVP 未配图标，桌面上是默认占位图。
- iOS 17.0 及以上；界面为 iPhone 优先，iPad 可运行但未专门适配。

## 免责声明

本项目为非官方第三方客户端，与哔哩哔哩（Bilibili）及其关联公司无任何隶属关系，仅供学习与技术交流。所有视频、图片、弹幕等内容版权归原作者及哔哩哔哩所有。使用本项目时请遵守当地法律法规与哔哩哔哩服务条款，因使用产生的后果由使用者自行承担。登录 Cookie 仅保存在本机钥匙串，不会上传到任何服务器。
