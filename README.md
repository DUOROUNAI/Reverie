<p align="center">
  <picture>
    <source media="(max-width: 760px)" srcset="windows/showcase/pages/film-mobile.png">
    <img src="windows/showcase/pages/film.png" width="100%" alt="Reverie for Windows · 不止是额度监控。哈基米与大肥鱼站在湖上月色的两侧，时钟在中央。">
  </picture>
</p>

<p align="center">
  <strong><a href="https://github.com/DUOROUNAI/Reverie/releases/tag/windows-v0.2.1">下载正式版 0.2.1</a></strong>　·　<a href="https://github.com/DUOROUNAI/Reverie/releases/download/windows-v0.2.2-preview.10/Reverie-0.2.2-preview.10-win-x64.exe">下载预览版 0.2.2-preview.10</a>　·　<a href="#第一次使用">第一次使用</a>　·　<a href="windows/docs/features-and-tests.md">25 项功能图解</a>　·　<a href="https://github.com/Rurutia-Artemis/Reverie">macOS 原作</a>
</p>

<p align="center">
  <strong>反馈 QQ 群 611971008</strong>　·　<a href="#遇到问题">遇到问题，来找我</a>　·　<a href="https://github.com/DUOROUNAI/Reverie/releases/tag/windows-v0.2.2-preview.10">预览版说明与校验文件</a>
</p>

**把普通扩展屏变成一眼看懂的 AI 用量看板。** Claude 还剩多少，GPT 什么时候重置，Gemini 够不够撑到下班？抬眼看一排圆环。用 DeepSeek 按量付费，还能单独看今天花了多少钱。

沿用 macOS 原作的额度环、双语歌词和版式工作台，**Windows 版新增 18 种积木**，还有独立账本、Wallpaper Engine 轮播、桌宠联动和副屏校色。没有副屏也能用主屏模拟器试排。

**想试桌宠光效？** 选 [0.2.2-preview.10](https://github.com/DUOROUNAI/Reverie/releases/tag/windows-v0.2.2-preview.10)，在「日常与场景 → 桌宠与光效」点「小窗试看」。[自动联动](windows/docs/presence.md)需要桌宠端提供状态，预览包未附带桌宠端扩展。

<p align="center">
  <picture>
    <source media="(max-width: 760px)" srcset="windows/showcase/pages/companions-mobile.png">
    <img src="windows/showcase/pages/companions.png" width="100%" alt="AI 额度还剩多少？DeepSeek 今天花了多少？同屏查看 Claude、GPT、Gemini 的额度和重置时间。Windows 新增 DeepSeek 按量账本和 Coopanion 桌宠开销，Spend 显示本机 Token。">
  </picture>
</p>

<p align="center">
  <picture>
    <source media="(max-width: 760px)" srcset="windows/showcase/pages/wallpaper-mobile.png">
    <img src="windows/showcase/pages/wallpaper.png" width="100%" alt="沿用 macOS 原作的双语歌词，歌曲有译文时原文与中文同步滚动。Windows 支持 Wallpaper Engine 动态壁纸、暂停后停留在壁纸页，以及按前台应用切页或调暗。">
  </picture>
</p>

<p align="center">
  <picture>
    <source media="(max-width: 760px)" srcset="windows/showcase/pages/listening-mobile.png">
    <img src="windows/showcase/pages/listening.png" width="100%" alt="桌宠思考时，四周亮起 AI 印象色，星点向内飘散。自动联动需桌宠提供状态。可直接在副屏试放壁纸，也可用主屏模拟器跟随本机。">
  </picture>
</p>

<p align="center">
  <picture>
    <source media="(max-width: 760px)" srcset="windows/showcase/pages/studio-mobile.png">
    <img src="windows/showcase/pages/studio.png" width="100%" alt="Windows 工作台与副屏使用淡粉、磨砂和 50% 氛围光。支持副屏校色，积木和积木盒的透明度可分开调。">
  </picture>
</p>

<p align="center">
  <picture>
    <source media="(max-width: 760px)" srcset="windows/showcase/pages/widgets-mobile.png">
    <img src="windows/showcase/pages/widgets.png" width="100%" alt="原作 13 种积木，Windows 新增 18 种。将天气和月历上下叠放，给壁纸空出一格，或用双环查看 CPU 和 GPU 占用率。">
  </picture>
</p>

<p align="center"><sub>图中为演示数据。封面双宠与多色光带为宣传画面，实际联动可跟随当前模型或固定一种颜色。<br><a href="windows/showcase/">查看界面原图</a>　·　<a href="windows/docs/comparison.md">逐项移植对照</a>　·　<a href="windows/docs/validation.md">实机验证记录</a></sub></p>

## 遇到问题

**网易云在放歌，副屏却显示「未在播放」？** 先在网易云音乐电脑版的设置里找「系统媒体控制（SMTC）」，确认已开启，再播放一首歌，看副屏是否出现歌名。Reverie 设置里的「运行中」只表示播放器已打开。[仍然没有歌名怎么办](windows/README.md#网易云播放检查)

**反馈 QQ 群 611971008**　·　[在 GitHub 提交问题](https://github.com/DUOROUNAI/Reverie/issues)

我是多肉奈。我的音响副屏最近寄回去换色了，身边能帮我拿副屏实测的朋友也很少，所以这版暂时没法给大家做实机演示。模拟器能看排版，却很难还原每个人的屏幕组合、缩放比例和睡眠唤醒后的表现。

如果你碰到问题，哪怕只出现过一次，也欢迎来群里告诉我。说说**做了什么、看到了什么**就好。比如「电脑睡醒后副屏还亮着，但时钟不见了」。不用懂技术，也不用先准备日志。用得顺利的话，也欢迎晒晒你的副屏型号、分辨率和缩放比例。谢谢大家帮我把 Reverie 放到更多真实的桌面上试一试！

**愿意多给一点线索？** 从 [Windows 0.2.2-preview.7](https://github.com/DUOROUNAI/Reverie/releases/tag/windows-v0.2.2-preview.7) 起，遇到问题时先别重启，打开「设置 → 屏幕与通用 → 系统 → 导出诊断报告」，保存 TXT。报告只留在本机，分享前请先检查。不要发送整个设置目录或账号凭据。[查看报告内容和限制](windows/README.md#诊断报告)

## 第一次使用

适用于 **Windows 10 版本 2004 及以上和 Windows 11 的 x64 设备**。打开对应发行页，在 **Assets** 中下载 `.exe` 安装包。

| 版本 | 主要功能 | 安装环境 |
| --- | --- | --- |
| [正式版 0.2.1](https://github.com/DUOROUNAI/Reverie/releases/tag/windows-v0.2.1) | 使用 AI 额度、按量账本、双语歌词、壁纸和时钟避让 | 需要 [.NET 9 桌面运行时 x64](https://dotnet.microsoft.com/download/dotnet/9.0) |
| [预览版 0.2.2-preview.10](https://github.com/DUOROUNAI/Reverie/releases/tag/windows-v0.2.2-preview.10) | 修正高缩放下托盘菜单点击失效的问题，窗口保护跳过跨屏截图浮层，支持一键导出诊断报告、桌宠光效和 **Reverie Lab** | 主程序和模拟器均自带运行环境 |

两个版本的安装包均未签名，发行页提供 SHA-256 校验文件。升级前请保存试排并退出 Reverie 和模拟器。预览版需要手动下载。

**选一种方式开始测试**

- **直接在副屏测试**　按 `Win + P` 选择「扩展」。打开 **Reverie**，选中目标屏幕。只想看壁纸、时钟和音乐，可以选「氛围模式」，关闭「显示 AI 用量和桌宠」后应用。在「壁纸与轮播」点「试放 30 秒」就能先看实屏效果，按 `Esc` 可提前结束。
- **在主屏用模拟器测试**　打开 **Reverie Simulator** 看离线示例。「跟随本机」读取已保存的设置，播放键和进度条会控制真实播放器。试排后点「送到工作台」，再点「应用到副屏」才会改变正式布局。[模拟器指南](windows/docs/preview-20261226.md)

<details>
<summary><strong>在哪里打开 Windows 版的特色功能？</strong>　壁纸、桌宠、场景和校色</summary>

- **壁纸与轮播**　在「轮播」里开启「播放时优先显示音乐」和「停播后停留在纯壁纸」。暂停约 5 秒后，壁纸会一直留在屏幕上。想继续自动翻页，关闭停留选项即可。壁纸可以独立成页、铺在音乐页下面，或放进一块积木。支持内置、本地图片与视频、Wallpaper Engine 已安装项目、本机收藏、Steam 公开收藏和创意工坊搜索。订阅与下载在 Steam 完成。不同项目支持的背景方式、取景和静音范围有差异。
- **日常与场景**　可设空闲 5、15 或 30 分钟后回到壁纸，夜里自动调暗，或按前台程序名切换到指定页面。观影时可保持当前页并调暗。按 `Ctrl + Alt + PgUp / PgDn` 手动翻页。
- **Coopanion 桌宠联动**　在「日常与场景」启用「时钟避让桌宠」。如果桌宠在整屏透明舞台上活动，还需打开「识别整屏桌宠」。保存后点「试看 2 分钟」，让桌宠经过大时钟。识别到遮挡且旁边有空位时，时钟会暂时让开。整屏识别默认关闭，只在本机内存中处理桌宠层。收到[桌宠状态信号](windows/docs/presence.md)后，还能随睡眠调暗、在思考时让四周泛起模型色，星点向内消散。印象色默认跟随 AI，也能手选固定色。状态信号需要桌宠端另行提供。
- **屏幕与通用**　普通窗口避让和光标锁可以分开设置，桌宠仍能走上副屏。校色按目标屏保存，仅影响应用支持的画面。
- **外观与字体**　窗口和副屏可以共用材质，积木和积木盒的透明度可分开调。分享主题时可以选择附带已保存的版式。

</details>

<details>
<summary><strong>31 种积木怎么数？</strong>　原作 13 种和 Windows 新增 18 种</summary>

| 来源 | 数量 | 内容 |
| --- | ---: | --- |
| 原作 v0.1.0 | 8 | 今日速览、时钟、额度卡、消费总额、消费明细、专辑封面、音乐控制、歌词与频谱 |
| 原作 v0.2.0 增加 | 5 | 电脑状态、天气、额度重置倒计时、专注计时、月历 |
| Windows 日常工具 | 6 | 日期卡、纪念日倒计时、待办、硬件状态、网络与电量、本地相册 |
| Windows 壁纸 | 1 | 动态壁纸 |
| Windows 独立账本 | 6 | DeepSeek 今日、余额、预算、模型、趋势、账户扣减 |
| Windows 桌宠 | 5 | Coopanion 当日汇总、三张桌宠开销卡、每日开销 |

以 macOS v0.2.0 为对照，按积木类型计数。同一块积木的不同尺寸只计一次。「日常」分类里有 10 种，其余分布在通用、账本和桌宠等分类中。

</details>

<details>
<summary><strong>音乐页沿用了哪些原作功能？</strong>　播放控制、进度条和待机画面</summary>

![原作双语歌词在 Windows 上的显示效果，译文跟在原文下方](windows/showcase/guide/dual-lyrics.png)

| 功能 | macOS 原作 v0.2.0 | Windows 版的变化 |
| --- | --- | --- |
| 听歌 | 已有封面、播放与暂停、切歌、滚动歌词、翻译和真实频谱 | 通过 Windows 媒体会话接入播放器，可尝试唤起已启用的播放器 |
| 进度 | 原作[进度条](app/Sources/UI/Components.swift#L351-L379)显示时间和播放位置 | 在支持的网易云版本中可拖动定位，松手后等待播放器确认。无法确认进度条位置时停止跳转 |
| 待机 | 已有[待机时钟](app/Sources/UI/MusicPage.swift#L70-L83)，也能[空闲切到额度页、恢复播放时切回](app/Sources/App/AppDelegate.swift#L334-L347) | 可将动态壁纸加入轮播，选「仅壁纸」或「带时钟」。暂停后仍能翻回音乐页查看上次的曲目 |

</details>

<details>
<summary><strong>数据从哪来？</strong>　音频、额度、Token 与独立账本</summary>

- 默认的无词律动只作示意。在「音乐播放 → 右侧区域」选「真实频谱」后，Windows 分析默认输出设备的混音，可能包含其他应用声音。不使用麦克风，不把音频写入文件。播放器支持的媒体控制和曲目信息各有差异。
- **Usage** 读取可用来源的额度和重置周期。**Spend** 以本机日志中的输入、输出和缓存读写为准，可看近 7 天和本月的总环、排行、趋势。缺少日志的部分无法计入。DeepSeek 与 Coopanion 的独立账本按来源保留金额和单位。DeepSeek 接口只查余额，账户扣减来自本机账本，桌宠开销单列。
- 只用音乐、时钟和壁纸无需配置 AI 服务。查询歌词、封面、天气、额度或创意工坊可能联网。桌宠卡只显示识别到的记录。

</details>

<details>
<summary><strong>原作与 Windows 适配</strong>　资源复用、已知差异、构建和回退</summary>

以 [macOS v0.2.0](https://github.com/Rurutia-Artemis/Reverie/tree/v0.2.0) 为基准。Windows 复用原作图标和部分字体，从 9 份 Swift 源文件同步主题、网格、氛围光和圆环等参数。C# 与 WPF 负责 Windows 端绘制和交互。字形、发光、部分动效和音频采集范围会有差异。Orca 账号归属管理还未完整移植，Android 遥控仍待跨设备验证。

下载完整的 `windows-preview` 分支后，打开 `windows/showcase/guide.html` 可以放大查看图解中的原图，打开 `windows/showcase/index.html` 可以拖动分界线对照两端画面。编译需要 .NET 9 SDK 和仓库内的原作资源。

保留安装器可用于更新、回退或卸载。应用内更新提醒只提示正式版，预览版请在[发行页](https://github.com/DUOROUNAI/Reverie/releases)手动查看。

[源码与构建](windows/README.md) · [设计输入与校准](windows/docs/port.md) · [安装与回退](windows/distribution/README.md) · [上游适配提案](https://github.com/Rurutia-Artemis/Reverie/pull/1)

</details>

---

**封面特别出演**　[Coopanion](https://github.com/Pal-AI-Lab/Coopanion)（凡特 · Pal-AI-Lab）
大肥鱼（鲸鲸）原设 · 溟月（上善无形）　｜　哈基米原设、DeepSeek 女仆装二创 · ZipZipPipe（胖次狐）

[macOS 原作 · Rurutia-Artemis](https://github.com/Rurutia-Artemis/Reverie)　/　[Windows 适配 · DUOROUNAI](https://github.com/DUOROUNAI)　/　[非商业许可 · PolyForm Noncommercial 1.0.0](LICENSE)

Required Notice: Copyright (c) 2026 Rurutia-Artemis (https://github.com/Rurutia-Artemis/Reverie)
