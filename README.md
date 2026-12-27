<p align="center"><img src="app/Resources/ReverieIcon1024.png" width="76" alt=""></p>
<h1 align="center">Reverie for Windows</h1>
<p align="center">让音响副屏跟着音乐切换，也给安静的时候留一片海。</p>

<p align="center"><b><a href="https://github.com/DUOROUNAI/Reverie/releases/tag/windows-v0.2.0-preview.2">下载 Windows 预览版</a></b>　·　<a href="#第一次使用">第一次使用</a>　·　<a href="windows/docs/comparison.md">移植对照</a>　·　<a href="https://github.com/Rurutia-Artemis/Reverie">macOS 原作</a></p>

![海上日落，1920 × 462 音响副屏](windows/showcase/sunset.png)

**Reverie** 把 Windows 的扩展显示器变成音乐面板、壁纸时钟或信息屏。手边没有音响屏，也可以直接在主屏打开模拟器。只用音乐、壁纸和时钟，无需登录或配置 AI 服务。

这是 [@DUOROUNAI](https://github.com/DUOROUNAI) 维护的 Windows 适配分支，基于 [@Rurutia-Artemis 的 Reverie v0.2.0](https://github.com/Rurutia-Artemis/Reverie/tree/v0.2.0)。沿用原作图标、配色和布局规则，用 WPF 接入 Windows 的屏幕、播放器与系统服务。

## 第一次使用

适用于 Windows 10 版本 2004 及以上的 x64 电脑（含 Windows 11）。需要 [.NET 9 桌面运行时 x64](https://dotnet.microsoft.com/download/dotnet/9.0)（.NET Desktop Runtime）。

1. 在 [Windows 发行页](https://github.com/DUOROUNAI/Reverie/releases/tag/windows-v0.2.0-preview.2) 下载 `Reverie-0.2.0-preview.2-win-x64.exe`。本版尚未签名，可用同页的 `.sha256` 文件核对下载内容。
2. 双击安装器完成安装。**想先看看效果**，在开始菜单打开 **Reverie Simulator**，选择「离线示例」。切到「跟随本机」后，音乐按钮会控制真实播放器。
3. **已经接好副屏**，先在 Windows 显示设置中选择「扩展这些显示器」，再打开 **Reverie**，依次选择屏幕、内容和轮播。以后从系统托盘打开设置。

保留安装器，后续可用它更新、回退或卸载。详见[安装与回退](windows/distribution/README.md)和[模拟器指南](windows/docs/preview-20261226.md)。

## 音乐响起，歌词跟上

![淡粉音乐页，专辑封面、进度控制和双语歌词](windows/showcase/music.png)

播放时可自动切到音乐页。暂停后保留上次的歌曲，翻回来还能接着听。默认显示滚动歌词，纯音乐可显示示意律动。需要真实频谱时，在「设置 → 音乐播放 → 右侧区域」开启。频谱会分析默认输出设备的混音，可能包含其他应用的声音。

## 从 31 种积木里挑你常看的

![电脑状态、天气、额度重置倒计时、专注计时和月历](windows/showcase/desk-night.png)

在主屏工作台里拖放、缩放，选择分页或一屏混搭。**13 种**对应原作，另有 **18 种** Windows 扩展，包含 6 种日常工具、6 种独立账本积木、5 种桌宠积木和 1 种动态壁纸积木。[逐项查看功能和平台差异](windows/docs/comparison.md)

可选的用量页按 Claude、GPT、Gemini 汇总本机记录的 Token。订阅用量不折算金额，独立账本另行展示。图中均为示例数据。

## 只想留一张壁纸

![湖上月色，淡粉主题的壁纸示例](windows/showcase/lake.png)

可以只看壁纸，也可以把时钟拖到喜欢的位置。支持内置画面、本地图片和视频，以及已安装的 Wallpaper Engine 项目。部分动态场景在模拟器中只显示封面，实际效果请在副屏试放。

<details>
<summary>从源码构建、查看原版对照</summary>

下载完整的 `windows-preview` 分支，在本机打开 `windows/showcase/index.html`，可以切换示例画面，拖动分界线查看两端差异。构建 Windows 版需要 .NET 9 SDK 和仓库内的原作资源。

[Windows 源码与构建步骤](windows/) · [设计输入与校准](windows/docs/port.md) · [原作中文说明](https://github.com/Rurutia-Artemis/Reverie/blob/main/README.zh-CN.md)

</details>

## 许可与致谢

感谢 Rurutia-Artemis 创作 Reverie。本分支沿用 [PolyForm Noncommercial 1.0.0 非商业许可](LICENSE)，请保留[依赖许可与原作者声明](windows/distribution/README.md)。

Required Notice: Copyright (c) 2026 Rurutia-Artemis (https://github.com/Rurutia-Artemis/Reverie)
