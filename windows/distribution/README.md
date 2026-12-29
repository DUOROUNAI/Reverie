# 本地发行与回退

请保留 `Reverie-版本-win-x64.exe`。安装器不联网，不需要管理员权限，也不会自动启动 Reverie。安装目标为 Windows 10 版本 2004（内部版本 19041）起和 Windows 11 的 x64 电脑。0.2.2-preview.6 给主程序和模拟器内置桌面运行环境，不改系统的 .NET。0.2.1 仍需要 [.NET 9 桌面运行时 x64](https://dotnet.microsoft.com/download/dotnet/9.0)。

## 给使用者

1. 保存设置，从托盘退出 Reverie 并关闭模拟器。双击安装器，确认版本与安装位置，点「安装」。
2. 从开始菜单打开 **Reverie Lab**，浏览与仓库[产品实验清单](../docs/features-and-tests.md)同源的 25 项成果。也可直接打开程序目录的 `Reverie-Lab.html`。在 Windows 开始菜单搜索 **Reverie Simulator** 试用示例副屏。需要真实预览时点 **跟随本机**，可读取已保存设置并实际控制播放器。搜索 **Reverie** 可打开正式程序。常规入口和以前的便携版共用当前用户的设置，同一时间只运行一个常规实例。
3. 更新时双击新安装器，点「安装此版本」。安装器只保留上一版，重复安装完全相同的版本会保留已有回退点。
4. 要退回上一版，打开安装器点「回退」，再点一次可以切回。如需退回 0.2.1，安装器会先查找旧版所需的 .NET 9 桌面运行时 x64，缺少时保留当前版。请使用新安装器处理两代程序。回退只换程序文件，设置格式是否向后兼容需要随版本检查。
5. 需要删除程序时，在安装器中点「卸载」并确认。它会移除受管的两个版本、指向安装目录的开始菜单入口及本程序设置的同路径登录启动项。保留 `%LOCALAPPDATA%\ReverieWin` 中的设置、缓存和凭据，也保留此前单独使用的便携版。要移除账号密钥时，先在「账号与接口」中清除。

程序目录在 `%LOCALAPPDATA%\Programs\Reverie for Windows\Current`。在安装目录额外放入的文件会随旧版目录移动，卸载或淘汰旧版后可在同级 `Retained-…` 中找回。如源文件或校验清单被修改，安装器会停止，保留原目录。开始菜单快捷方式受组织策略限制时，仍可从程序目录打开主程序。

## 给维护者

Windows 独立编号。在 [ReverieWin.csproj](../ReverieWin/ReverieWin.csproj) 更新 `Version`，同时更新[移植对照](../docs/comparison.md)和[产品实验清单](../docs/features-and-tests.md)中的 Windows 版本。原作的 `app/VERSION` 只标识 Mac 对照基准。维护 Windows 时保留这个文件。

在仓库的 `windows` 目录用 PowerShell 7 运行以下命令。发行构建需要 .NET 10 SDK、Node.js、.NET Framework 4.x 编译器和首次还原依赖所需的网络或缓存。独立运行的 .NET 9 源码校准保留原入口。

```powershell
node distribution/sync-design.mjs --check
node distribution/check-comparison.mjs
.\tests\Calibration\RunOffline.ps1 -Bundled -Output _shots/bundle/cal
dotnet publish ReverieWin/ReverieWin.csproj -c Release -p:ReverieBundle=true -o _shots/bundle/app
.\distribution\Build.ps1 -ReleaseDir _shots/bundle/app -Test
.\distribution\SourceAudit.ps1
```

### 版本和发布

- 打包脚本从 Windows 项目取版本号，核对 EXE、DLL 和依赖清单。可选参数 `-Version` 只用于核对期望值。换版本后重新构建，保留已发布的同名文件和标签。
- 预览版使用 `X.Y.Z-preview.N` 并在发行页勾选预发布。用户可以手动下载。应用更新提醒和原仓库自动同步都会跳过预览版、草稿和缺少对应安装包的版本。
- 正式版使用 `X.Y.Z`。在 [Windows 发行页](https://github.com/DUOROUNAI/Reverie/releases) 选择已验收的 `windows-preview` 提交，创建 `windows-vX.Y.Z` 标签，附上 `Reverie-X.Y.Z-win-x64.exe` 和校验文件。首次正式版可与已发预览版的三段数字相同，之后递增。
- [原仓库同步任务](https://github.com/Rurutia-Artemis/Reverie/actions/workflows/windows-sync.yml) 在有新正式版时构建并校准。通过后仅同步该标签的 `windows/` 到原仓库 `windows` 分支。个人产品首页与安装包由 Windows 仓库维护。手动运行时默认只演练，若没有候选版本会使用固定的公开预览版。

### 安装包核对

- 产物在 `_shots/packages`，包含单文件安装器和独立 SHA-256 校验值。安装器未签名，校验值可核对传输完整性，不能代替发布者签名。安装前可用 `Get-FileHash -Algorithm SHA256` 比较。
- `Files.txt` 列出旧版程序依赖，供旧包迁移及新包应用层校验。新版另外检查运行时的来源、版本、必需文件、应用程序集及单文件摘要。同时逐一核对随附的五个 WPF 原生库，启动时无需将其解压到临时目录。仅打包正式 EXE、这五个库、图标、清单页面和许可等指定文件。`audit` 含本机还原路径，仅限本机核对，禁止分发。请勿将整个 publish 目录发给用户。
- 随包附上[原作非商业许可](../../LICENSE)及其 Required Notice、[历史 MIT 声明](../docs/attribution/Reverie-MIT.txt)、[NAudio](NAudio-MIT.txt)、[网易云进度适配参考实现](CloudMusicPlayer-MIT.txt)和 [Rounded M+ 1c](../../app/Resources/Fonts/M+Rounded1c-LICENSE.txt) 许可。还附上 .NET 与 Windows Desktop 运行时许可及第三方声明。使用原仓库的两份 Rounded M+ 字体。未随包分发方圆体、派生字形或生成工具。另见 [Microsoft SDK 许可入口](https://aka.ms/WinSDKLicenseURL)。发布前复核授权、签名和实屏显示。
- `-Test` 额外生成仅供演练的程序，在 `_shots/release-test` 的独立目录测试解包、逐文件校验、不同版本标记之间的升级/回退、中断恢复、异常清单与被篡改文件、卸载时保留额外文件。它不会启动正式程序、创建开始菜单项或写注册表。本版安装器可识别三代文件格式。干净 Windows 设备上的首次启动、快捷方式、旧版迁移与回退、卸载后登录仍需单独实测。
- `SourceAudit.ps1` 检查当前 Git 跟踪文件和未忽略的新文件，可选 `-ReviewTerms` 传入需人工复核的称呼。它只显示路径、行号及类别，不输出命中原文。历史仅检查路径名。发源码前另建干净快照，排除本机目录、旧 Git 对象、单独的 `tools/MiniPanel` 和字体生成工具。人工核对截图、图标、示例数据、依赖授权及历史。脚本通过不代表已经全面脱敏。
