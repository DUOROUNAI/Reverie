<p align="center">
  <strong><a href="https://github.com/DUOROUNAI/Reverie/releases/tag/windows-v0.2.0-preview.2">下载 Windows x64 预览版</a></strong>　·　<a href="#第一次使用">第一次使用</a>　·　<a href="windows/docs/comparison.md">逐项移植对照</a>　·　<a href="https://github.com/Rurutia-Artemis/Reverie">macOS 原作</a>
</p>

<p align="center">
  <picture>
    <source media="(max-width: 760px)" srcset="windows/showcase/pages/listening-mobile.png">
    <img src="windows/showcase/pages/listening.png" width="100%" alt="Reverie for Windows · Windows 新增网易云后台拖动进度、停歌回到壁纸时钟，以及跟随本机的主屏模拟器。">
  </picture>
</p>

<p align="center">
  <picture>
    <source media="(max-width: 760px)" srcset="windows/showcase/pages/wallpaper-mobile.png">
    <img src="windows/showcase/pages/wallpaper.png" width="100%" alt="壁纸和场景 · 可从 Wallpaper Engine 搜索或选择壁纸，调取景和静音。按前台应用切页或调暗，动态壁纸还能单独做积木。">
  </picture>
</p>

<p align="center">
  <picture>
    <source media="(max-width: 760px)" srcset="windows/showcase/pages/companions-mobile.png">
    <img src="windows/showcase/pages/companions.png" width="100%" alt="桌宠与用量 · 时钟避让桌宠，Coopanion 按桌宠显示模型和开销。DeepSeek 独立记账，Spend 统计本机 Token，Usage 看额度。">
  </picture>
</p>

<p align="center">
  <picture>
    <source media="(max-width: 760px)" srcset="windows/showcase/pages/widgets-mobile.png">
    <img src="windows/showcase/pages/widgets.png" width="100%" alt="原作与移植 · macOS 和 Windows 的日常积木同屏对照。13 种原作积木之外，另有日常工具 6 种、动态壁纸 1 种、独立账本 6 种和桌宠 5 种。">
  </picture>
</p>

<p align="center">
  <picture>
    <source media="(max-width: 760px)" srcset="windows/showcase/pages/studio-mobile.png">
    <img src="windows/showcase/pages/studio.png" width="100%" alt="版式与外观 · 在主屏试排布局，选择磨砂、丝绒或极光，调节积木透明度。用两块屏上的色卡校正副屏冷暖和色调。">
  </picture>
</p>

<p align="center"><sub>以上均为示例画面。原作截图来自 Rurutia-Artemis，Windows 画面使用离线样例。<a href="windows/showcase/">查看界面原图</a></sub></p>

## 第一次使用

从[发行页](https://github.com/DUOROUNAI/Reverie/releases/tag/windows-v0.2.0-preview.2)下载 **Reverie-0.2.0-preview.2-win-x64.exe**。适用于 Windows 10 版本 2004 及以上的 x64 设备（含 Windows 11），需要 [.NET 9 桌面运行时 x64](https://dotnet.microsoft.com/download/dotnet/9.0)。安装器尚未签名，同页提供 SHA-256 校验文件。

- **有音响屏**　把 Windows 显示模式设为「扩展」，打开 **Reverie**，选中副屏。想只看音乐和壁纸，选「氛围模式」和「带时钟」，轮播只留音乐和时钟，关闭「显示 AI 用量和桌宠」后应用。以后可从系统托盘打开设置。
- **先用主屏**　打开 **Reverie Simulator** 看离线示例。「跟随本机」读取已保存的设置，播放键和进度条会控制真实播放器。试排后点「送到工作台」，再点「应用到副屏」才会改变正式布局。[模拟器指南](windows/docs/preview-20261226.md)

<details>
<summary><strong>Windows 版多了哪些玩法？</strong>　查看设置入口和使用条件</summary>

- **音乐播放**　保留原作的封面、同步歌词、翻译和真实频谱。Windows 增加高清封面缓存和网易云后台定位，松开进度条后等待播放器确认。无法识别界面时会停止跳转。播放器没开时，可尝试从面板唤起。暂停的曲目在本次运行中保留。
- **壁纸与轮播**　开启「播放时优先显示音乐」。壁纸可以独立成页、铺在音乐页下面，或放进一块积木。支持内置、本地图片与视频、Wallpaper Engine 已安装项目、本机收藏、Steam 公开收藏和创意工坊搜索。订阅与下载在 Steam 完成。不同项目支持的背景方式、取景和静音范围有差异。
- **日常与场景**　可设空闲 5、15 或 30 分钟后回到壁纸，夜里自动调暗，或按前台程序名切换到指定页面。观影时可保持当前页并调暗。按 `Ctrl + Alt + PgUp / PgDn` 手动翻页。
- **桌宠联动**　「时钟避让桌宠」会临时移动时钟，保留你存好的位置。收到[桌宠状态信号](windows/docs/presence.md)后，还能随睡眠调暗、在思考时显示模型色光点。状态信号需要桌宠端另行提供。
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

18 种扩展按原作 v0.2.0 对照计数。Windows 旧版已有它们，也有天气和专注计时。这次补入月历、电脑状态和额度重置倒计时，从 28 种增至 31 种。「日常」分类只包含其中 10 种。

</details>

<details>
<summary><strong>数据从哪来？</strong>　音频、额度、Token 与独立账本</summary>

- 默认的无词律动只作示意。在「音乐播放 → 右侧区域」选「真实频谱」后，Windows 分析默认输出设备的混音，可能包含其他应用声音。不使用麦克风，不把音频写入文件。播放器支持的媒体控制和曲目信息各有差异。
- **Usage** 读取可用来源的额度和重置周期。**Spend** 以本机日志中的输入、输出和缓存读写为准，可看近 7 天和本月的总环、排行、趋势。缺少日志的部分无法计入。DeepSeek 与 Coopanion 的独立账本按来源保留金额和单位。
- 只用音乐、时钟和壁纸无需配置 AI 服务。查询歌词、封面、天气、额度或创意工坊可能联网。桌宠卡只显示识别到的记录。

</details>

<details>
<summary><strong>原作与 Windows 适配</strong>　资源复用、已知差异、构建和回退</summary>

以 [macOS v0.2.0](https://github.com/Rurutia-Artemis/Reverie/tree/v0.2.0) 为基准。Windows 复用原作图标和部分字体，从 9 份 Swift 源文件同步主题、网格、氛围光和圆环等参数。C# 与 WPF 负责 Windows 端绘制和交互。字形、发光、部分动效和音频采集范围会有差异。Orca 账号归属管理还未完整移植，Android 遥控仍待跨设备验证。

下载完整的 `windows-preview` 分支后，打开 `windows/showcase/guide.html` 可以放大查看每张原图，打开 `windows/showcase/index.html` 可以拖动分界线对照两端画面。编译需要 .NET 9 SDK 和仓库内的原作资源。

保留安装器可用于更新、回退或卸载。应用内更新提醒只提示正式版，预览版请在[发行页](https://github.com/DUOROUNAI/Reverie/releases)手动查看。

[源码与构建](windows/README.md) · [设计输入与校准](windows/docs/port.md) · [安装与回退](windows/distribution/README.md) · [上游适配提案](https://github.com/Rurutia-Artemis/Reverie/pull/1)

</details>

---

[macOS 原作 · Rurutia-Artemis](https://github.com/Rurutia-Artemis/Reverie)　/　[Windows 适配 · DUOROUNAI](https://github.com/DUOROUNAI)　/　[非商业许可 · PolyForm Noncommercial 1.0.0](LICENSE)

Required Notice: Copyright (c) 2026 Rurutia-Artemis (https://github.com/Rurutia-Artemis/Reverie)
