<p align="center">
  <img src="windows/showcase/hero-windows.svg" width="100%" alt="Reverie for Windows · 把音响副屏变成音乐面板、壁纸时钟和日常信息屏">
</p>

<p align="center">
  <strong><a href="https://github.com/DUOROUNAI/Reverie/releases/tag/windows-v0.2.0-preview.2">下载 Windows x64 预览版</a></strong>　·　<a href="#第一次使用">第一次使用</a>　·　<a href="#版式工作台">版式工作台</a>　·　<a href="#从原作到-windows">移植对照</a>　·　<a href="https://github.com/Rurutia-Artemis/Reverie">macOS 原作</a>
</p>

**Reverie for Windows** 让桌上的小屏幕跟着你听歌。播放时看封面和同步歌词，暂停后回到喜欢的壁纸。想看天气、专注计时或电脑状态，就把它们排在同一页。

<p align="center"><img src="windows/showcase/playing.png" width="100%" alt="播放中，日落封面旁是曲目信息和进度条，滚动歌词在右侧高亮"></p>
<p align="center"><img src="windows/showcase/clock.png" width="100%" alt="停下来，海上日落铺满音响屏，左边只留下时间和日期"></p>

<p align="center"><sub>播放与待机 · 1920 × 462 音响屏布局。界面图均来自 Windows 版离线示例。</sub></p>

## 第一次使用

只听歌、看时间、换壁纸，**无需 AI 账号、密钥或桌宠**。还没接副屏也能试。

准备 Windows 10 版本 2004 或更新的 x64 系统（含 Windows 11）和 [.NET 9 桌面运行时 x64](https://dotnet.microsoft.com/download/dotnet/9.0)。在[发行页](https://github.com/DUOROUNAI/Reverie/releases/tag/windows-v0.2.0-preview.2)下载 `Reverie-0.2.0-preview.2-win-x64.exe`。安装器尚未签名，同页提供 SHA-256 校验文件。双击安装后，从开始菜单选择一个入口。

- **有副屏，打开 Reverie**　在 Windows 显示设置里选择「扩展这些显示器」。首次引导里选中音响屏，在「氛围模式」下选好壁纸和「带时钟」。轮播只留时钟和音乐，关闭「显示 AI 用量和桌宠」，再点应用。以后从系统托盘打开设置。
- **只有主屏，打开 Reverie Simulator**　用「离线示例」看效果，或切到「跟随本机」读取已保存的设置和真实数据。跟随本机时，播放键和进度条会直接控制播放器。

<p align="center"><img src="windows/showcase/simulator.png" width="94%" alt="主屏模拟器，画布中是湖上月色，顶栏可选择模拟尺寸和跟随本机，底部可翻页"></p>

<details>
<summary><strong>在模拟器里试排，满意后再送到副屏</strong></summary>

在「跟随本机」里点「版式试排」，拖动积木，点「对照」查看改动前后。可以把不同排布存入工作、听歌、睡眠和游戏四个方案。点「送到工作台」，确认后再点「应用到副屏」，试排才会生效。

按 `F11` 收起工具栏，`Esc` 恢复，`F8` 只保存画布。分享图片前留意真实账目和账号信息。[查看模拟器指南](windows/docs/preview-20261226.md)

</details>

## 让音乐和壁纸接力

在 **设置 → 壁纸与轮播 → 轮播** 打开「播放时优先显示音乐」。播歌时自动切入，暂停后回到壁纸。再翻到音乐页，封面、进度和已有歌词会停在暂停时的位置，直到换歌或退出应用。

<p align="center"><img src="windows/showcase/music.png" width="100%" alt="暂停后的音乐页保留曲名、封面、进度和双语歌词，背景是淡粉主题的湖上月色"></p>

**封面和歌词**　优先加载并缓存高清封面。可以让背景跟着专辑换色，也可以关闭染色，留出整张壁纸。网易云音乐、QQ 音乐、Spotify 等播放器能提供哪些信息和控制，取决于它们对 Windows 媒体会话的支持。

**在副屏上控制网易云**　Windows 版支持后台调进度。松手后滑块先停在你选的位置，等播放器确认再跟着走。遇到无法识别的新版界面会停止跳转，避免误点。播放器还没打开时，点播放键可以尝试唤起已启用的播放器。

<details>
<summary>纯音乐的律动和真实频谱有什么区别？</summary>

原作已有滚动歌词、翻译和真实频谱。Windows 版会等歌词查询结束，只有「纯音乐，请欣赏」这类提示时显示示意律动，不自动采集声音。

要让线条跟着声音变化，在 **设置 → 音乐播放 → 右侧区域** 选择「真实频谱」。Windows 分析默认播放设备的混音，可能包含其他应用的声音。不使用麦克风，不把音频写入文件。

</details>

**安静时**　保留「海上日落」，换成淡粉主题的「湖上月色」，或挑一段自己的视频。把时钟拖到画面留白处，调好上下取景，再点「试放 30 秒」看它在长屏上的效果。

<p align="center">
  <img src="windows/showcase/rotation.png" width="49%" alt="壁纸与轮播设置，湖上月色上叠有可拖动的时钟">
  <img src="windows/showcase/aurora.png" width="49%" alt="外观与字体设置，淡粉主题搭配极光材质">
</p>

- **Wallpaper Engine**　在壁纸库里选已安装项目、查看本机收藏或 Steam 公开收藏，也能搜索创意工坊。订阅和下载在 Steam 完成。部分场景预览只显示封面，动态效果请在副屏试放。
- **壁纸和声音**　可以单独轮播壁纸页、把壁纸铺在页面后面，或只放进一块积木。可用方式取决于项目格式。Reverie 接管的壁纸默认静音，开关只控制受支持的壁纸播放实例。
- **光线和颜色**　设置窗口与副屏共用主题。可选磨砂、丝绒、极光等质感，单独调整积木透明度。副屏偏冷或偏暖时，用主屏参考色卡对照调整，只影响 Reverie 支持的画面。

## 版式工作台

**把每天最常看的几件事摆在一起。** 左边看电脑负载和天气预报，中间看额度何时重置，右边留给一轮专注和本月日历。

<p align="center"><img src="windows/showcase/desk-night.png" width="100%" alt="电脑状态、天气、额度重置倒计时、专注计时和月历横向排在一页"></p>

在主屏打开「版式工作台」，从积木盒拖进画布，拖动换位，拉边调整大小。可以分页，也可以一屏混搭。画布会适应 2304 × 528 长屏、1920 × 462 音响屏或竖屏。电脑状态、天气等 7 种积木还可以一键切换大、中、小三种版式。

<p align="center"><img src="windows/showcase/studio.png" width="88%" alt="Windows 版式工作台，上方预览额度页，下方日常分类可选十种积木"></p>

**共 31 种积木**，其中 13 种对应 macOS 原作，18 种是 Windows 扩展。「日常」里的 10 种包括 4 种原作积木和 6 种 Windows 工具。

| 来源 | 数量 | 可以放上屏的内容 |
| --- | ---: | --- |
| 原作 v0.1.0 | 8 | 今日速览、时钟、额度卡、消费总额、消费明细、专辑封面、音乐控制、歌词与频谱 |
| 原作 v0.2.0 新增 | 5 | 电脑状态、天气、额度重置倒计时、专注计时、月历 |
| Windows 日常工具 | 6 | 日期卡、纪念日倒计时、待办、硬件状态、网络与电量、本地相册 |
| Windows 壁纸 | 1 | 动态壁纸 |
| Windows 独立账本 | 6 | DeepSeek 今日、余额、预算、模型、趋势、账户扣减 |
| Windows 桌宠 | 5 | Coopanion 当日汇总、三张桌宠开销卡、每日开销 |

<details>
<summary>已经在用旧版 Windows，为什么从 28 种变成了 31 种？</summary>

Windows 旧版已有天气、专注计时和全部 18 种扩展。这次补入「日常」的月历、电脑状态，以及「通用」的额度重置倒计时。天气和专注计时也跟进了原作的新版布局。不同尺寸、主题和同一积木的多个实例都只计一次。

</details>

## 看额度，也看本机用量

**Usage · 还剩多少**　按 Claude、GPT、Gemini 查看可读取的额度、重置时间和周期进度。来源如果提供共享额度，同一组里的模型共用这份额度。

<p align="center"><img src="windows/showcase/usage.png" width="100%" alt="Usage 的三组彩色额度环和周期进度"></p>

**Spend · 用了多少**　保留原作的总环、模型分栏、排行和趋势，把按 API 单价估算的金额换成**本机记录的 Token**。可切换近 7 天和本月，统计输入、输出和缓存读写。图中的 52.2M 代表约 5,220 万个 Token。换过设备或缺少日志时，只统计本机能读到的部分。

<p align="center"><img src="windows/showcase/tokens.png" width="100%" alt="Spend 的近七天 Token 总环，右侧按模型展示明细和每日柱状图"></p>

**Coopanion · 每只桌宠用哪个模型**　只显示有可用记录的桌宠和对应模型。一个伙伴就看一张卡，多个伙伴可以并排看。示例中的金额来自独立的演示账本，和上方的 Token 分开计算。

<p align="center"><img src="windows/showcase/pets.png" width="100%" alt="三只示例桌宠各自的模型和开销，右侧按天汇总"></p>

<details>
<summary><strong>DeepSeek 独立账本</strong> · 查看余额、预算和账户扣减</summary>

单独接入账本后，按来源提供的单位查看余额、预算进度、模型明细与扣减趋势。无需使用桌宠。

<p align="center"><img src="windows/showcase/ledger.png" width="100%" alt="独立账本的余额、预算环和近七天扣减趋势"></p>

</details>

## 从原作到 Windows

[**Rurutia-Artemis**](https://github.com/Rurutia-Artemis/Reverie) 创作了 macOS 版 Reverie。[**DUOROUNAI**](https://github.com/DUOROUNAI) 以 [v0.2.0](https://github.com/Rurutia-Artemis/Reverie/tree/v0.2.0) 为基准维护 Windows 适配。两端共享原作的图标、部分字体和设计参数，Windows 端用 C# 与 WPF 实现交互和绘制。

| 你看到的变化 | Windows 版做了什么 |
| --- | --- |
| 原作的外观和动效 | 从 9 份 Swift 源文件同步主题色、网格、氛围光、卡片尺寸和圆环比例等参数。跟进换歌过渡和歌词逐句滚动，保留系统字体回退。 |
| 音响屏与桌面 | 接入 Windows 媒体会话、系统托盘和扩展显示。用 `Ctrl + Alt + PgUp / PgDn` 翻页。普通窗口避让与光标锁分开设置，桌宠可以自由跨屏。 |
| Windows 扩展 | 加入主屏模拟器、壁纸库与轮播、副屏校色、网易云后台定位、独立账本和桌宠联动。 |
| 仍有差异 | 字形、发光、音频采集范围和播放器支持度因平台而异。原作的 Orca 账号归属管理尚未完整移植，Android 遥控仍待跨设备验证。 |

[逐项功能与源码对照](windows/docs/comparison.md) · [设计参数与画面校准](windows/docs/port.md) · [macOS 原作中文介绍](https://github.com/Rurutia-Artemis/Reverie/blob/main/README.zh-CN.md) · [上游适配提案](https://github.com/Rurutia-Artemis/Reverie/pull/1)

<details>
<summary><strong>安装维护、数据来源与源码构建</strong></summary>

- **更新与回退**　保留安装器，可用于更新、回退到上一版或卸载。应用内的可选更新提醒只提示正式版，预览版请查看 [Windows 发行页](https://github.com/DUOROUNAI/Reverie/releases)。[查看卸载时保留的数据](windows/distribution/README.md)
- **数据来源**　离线示例使用固定数据。真实模式根据启用的功能读取媒体会话、本机用量记录和已接入的服务。查询歌词、封面、天气、额度和创意工坊时可能联网。
- **构建与对照**　下载完整的 `windows-preview` 分支，用 .NET 9 SDK 按 [Windows 构建说明](windows/README.md)运行。也可以双击仓库中的 `windows/showcase/index.html`，离线切换主题，拖动分界线对照两端画面。

</details>

---

沿用原作的 [PolyForm Noncommercial 1.0.0 非商业许可](LICENSE)。分发时请保留[原作者声明与依赖许可](windows/distribution/README.md)。

Required Notice: Copyright (c) 2026 Rurutia-Artemis (https://github.com/Rurutia-Artemis/Reverie)
