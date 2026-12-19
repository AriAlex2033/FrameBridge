<h1 align="center">FrameBridge</h1>
<p align="center">Extend or mirror your Mac through an UltraStudio Monitor 3G. Switch back to DaVinci Resolve with one click, or let the monitor follow you between apps.</p>

<p align="center"><a href="https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.13/FrameBridge-1.0.13-macOS-arm64.zip"><img src="Docs/Images/download-en.svg" width="352" alt="Download FrameBridge 1.0.13 for Mac"></a></p>

<p align="center"><a href="https://arialex2033.github.io/FrameBridge/FrameBridge-1.0.13-en.pdf"><strong>Quick start · PDF</strong></a>　·　<a href="https://arialex2033.github.io/FrameBridge/">Website</a>　·　<a href="#full-user-guide">Full guide</a></p>

<details>
<summary><strong>简体中文 · 展开单页图解和完整使用指南</strong></summary>

<p align="center"><strong>用 UltraStudio Monitor 3G 扩展或镜像 Mac 桌面。可以一键切回达芬奇，也可以让监视器跟着前台应用切换。</strong></p>

<p align="center"><a href="https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.13/FrameBridge-1.0.13-macOS-arm64.zip"><img src="Docs/Images/download-zh.svg" width="352" alt="下载映桥 1.0.13 Mac 版"></a></p>

<p align="center"><a href="https://arialex2033.github.io/FrameBridge/FrameBridge-1.0.13-zh.pdf"><strong>快速上手 · 单页 PDF</strong></a>　·　<a href="https://arialex2033.github.io/FrameBridge/?lang=zh">中文介绍页</a>　·　<a href="#映桥完整使用指南">完整教程</a></p>

<p align="center">
  <a href="https://arialex2033.github.io/FrameBridge/FrameBridge-1.0.13-zh.pdf"><img src="Docs/site/FrameBridge-1.0.13-zh.png" width="780" alt="用雷雳线连接上屏卡，接好监视器，安装映桥，检查测试图，再选扩展屏并允许屏幕录制。"></a>
</p>

## 映桥完整使用指南

[接线与下载](#接线与下载) · [第一次使用](#第一次使用) · [镜像与排列](#镜像与排列) · [色彩](#扩展屏与镜像色彩) · [延迟](#延迟) · [达芬奇切换](#达芬奇切换) · [常见问题](#常见问题)

<!-- guide:zh -->

### 接线与下载

使用 Apple 芯片 Mac 和 macOS 26 或更高版本。用雷雳线连接 UltraStudio Monitor 3G，另一端通过 SDI 或 HDMI 连接监视器。安装 [Blackmagic Desktop Video](https://www.blackmagicdesign.com/support/family/capture-and-playback)，在 Desktop Video Setup 中确认设备可见。请先确认上屏卡没有用于直播或录制。

下载 [Mac 安装包](https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.13/FrameBridge-1.0.13-macOS-arm64.zip)。1.0.13 正式包使用 Developer ID 签名并通过 Apple 公证。解压安装包，将「映桥.app」拖入「应用程序」。

<details>
<summary>可选 · 校验安装包的 SHA-256</summary>

下载[配套校验文件](https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.13/FrameBridge-1.0.13-macOS-arm64.zip.sha256)，与 ZIP 放在同一文件夹。若两份文件都在「下载」，可在终端运行下面的命令。看到文件名后显示 `OK` 即表示校验通过。校验失败时请停止安装，重新下载同一版本的两个文件。

```sh
cd ~/Downloads
shasum -a 256 -c FrameBridge-1.0.13-macOS-arm64.zip.sha256
```

</details>

### 第一次使用

首次使用默认 **60 fps**，开启「优先低延迟」，关闭「切换时保留扩展屏」。升级会保留已保存的选择。首次提示可选「暂不开启」直接收起。「查看用法」只打开说明，以后可在「… → 达芬奇切换指南」里再看。

1. 从「应用程序」打开映桥。启动时默认选中「达芬奇」，映桥不占用上屏卡。此时显示「未输出」是正常的。
2. 确认面板显示 UltraStudio Monitor 3G。点右上角「…」并开启「测试图」。正常应看到彩条、灰阶和移动的青色短条。测试图无需屏幕录制权限。看到彩条后，关闭「测试图」。
3. 选择「扩展屏」，按提示在系统设置中给「映桥」开启屏幕录制权限。若 macOS 提示重新打开，重开后再次选择「扩展屏」。采集来源限于映桥虚拟屏或指定的镜像屏，包含指针，不采集音频、不存储画面。
4. 点击「…」里的「排列显示器」，在系统设置里拖动映桥副屏。位置按连接的显示器组合保存。默认情况下，选择「达芬奇」会停止输出并移除映桥显示器，窗口由 macOS 重新安置。
5. 若监视器不支持 1080p60，可点右下角的帧率试一下 1080p24。修改帧率会重连虚拟屏，建议在移动工作窗口前完成。默认使用 Rec.709、Gamma 2.4、D65 和 8 位限幅 Y′CbCr 4:2:2。桌面路径包含 macOS 色彩管理与缓冲，调色审看请切回达芬奇原生输出。

<p>
  <img src="Docs/Images/Resolve.png" width="354" alt="达芬奇待机，上屏卡已释放">
  <img src="Docs/Images/Panel.png" width="354" alt="开启扩展屏，示例为每秒 60 帧">
</p>

上图用示例数据展示了待机和已连接两种状态。显示「上屏卡已释放」意味着映桥没有占用设备。

### 常用功能

- **选择输出格式**。点右下角帧率，选择 1080p60、1080p59.94、1080p50、1080p30 或 1080p24。50 fps 及以上时，映桥仅在自己输出期间将 3G-SDI 设为 Level A，退出、停止或切回达芬奇时释放临时配置。不会写入 Desktop Video 的默认制式。
- **核对信号**。把指针停在左下角的「1080p SDR」上，查看驱动回读的制式或硬件时钟核验结果。监视器实际收到的制式请看监视器输入信息。
- **HiDPI**。选「… → 扩展屏 HiDPI（960 × 540）」。桌面以 960 × 540 个逻辑点布局，2 倍渲染到 1920 × 1080。字和控件会变大。切换会重建映桥屏，窗口可能重新排列。选项会保存，镜像期间请先切回扩展屏。
- **拍照测延迟**。先选「扩展屏」，再选「… → 双屏延迟测试」。把主屏和监视器的数字放在手机取景框里相近的高度，同框拍照。用同一张照片中的主屏毫秒数减去监视器毫秒数，建议拍五次取中位数。按「结束测试」同时收起两个计时窗。重选帧率会重新开始计时。
- **同时使用拓屏**。重连时，映桥先核对独立屏幕身份、采集范围与颜色信息。若系统错误地返回手机屏，映桥会丢弃该帧并改用映桥屏的全局坐标采集。只有在「镜像」菜单主动选择手机时才使用手机画面。手动选手机时不把手机加入 macOS 镜像组。

### 镜像与排列

在面板中点「镜像」并选择来源。映桥会直接采集所选屏幕，无需新建显示器或加入系统镜像组。扩展屏已启用时，也可以在「系统设置 → 显示器」选中「映桥 · FrameBridge」，将用途改为某台显示器的镜像。状态行显示当前来源。点「扩展屏」回到独立桌面。镜像会把所选屏幕上的窗口、指针和通知一同送往监视器，非 16∶9 画面按原比例居中并留黑边。

连接扩展屏时，映桥会在条件允许时保留其他外接显示器原有的信号格式，减少闪黑。要减少反复连接，也可以打开「… → 切换时保留扩展屏」。先用一次扩展屏，之后切到镜像或达芬奇时，映桥会保留这块桌面，切回时可直接复用。此项默认关闭。保留期间鼠标和窗口仍可能移入看不见的桌面。关闭选项、让 Mac 睡眠或退出映桥可移除闲置的扩展屏。首次接入、移除及更改显示模式时仍可能闪黑。

选择镜像后，如果设备正忙、未接入或缺少权限，面板与右键菜单会显示「等待镜像」及目标屏幕。条件满足后会尝试连接，点「取消」或「取消等待镜像」可回到待机。断开来源后请重新选择。

映桥按显示器 UUID 组合记录扩展屏连接在哪块屏幕、哪条边和偏移多少。镜像期间不覆盖扩展屏的位置。没有历史记录时，优先保留 macOS 当前的有效排列。若从 0.3 升级，首次使用请排一次屏幕。

### 紧凑面板

拖动左上角的设备图标或标题可移动独立窗口，重新打开时会保留位置。点菜单栏的上屏卡图标展开面板，再点一次收起。启用系统的「减弱动态效果」时，面板会直接显示。独立窗口和菜单栏弹窗使用同一套深浅色界面。面板高度随文字、权限请求和设备状态调整。点击右上角「×」只收起面板，可从「…」或右键点击菜单栏图标选择「退出映桥」，释放设备并关闭应用。

右上角「…」里可打开「随达芬奇启动和退出自动切换」。启用后状态行显示「自动」，顶部滑块标出当前信号源。手动选择来源会退出自动模式。关闭自动选项会保留当前选择。每次重启默认让出设备。

在「… → 语言…」中选择系统语言或指定映桥界面语言。GitHub 教程顶部的语言按钮只切换文档。

在「… → 全屏菜单栏…」里开启「全屏时自动隐藏」后，把鼠标贴到屏幕最顶边可显示菜单栏，移出菜单区域会收起。此设置会影响当前用户所有屏幕的全屏窗口，退出后仍有效。若系统菜单栏卡住，且界面出现「重新载入菜单栏…」，确认后所有屏幕的菜单栏会短暂消失，已打开的菜单也会关闭。

### 扩展屏与镜像色彩

<img src="Docs/Images/ColorOptions.png" width="354" alt="色彩设置中的描述文件、色彩空间、Gamma 和白点">

点面板底部的彩色按钮或「… → 色彩设置」。选择「色彩空间」会载入该空间的建议 Gamma 和白点，随后可分别修改。点「恢复 709」回到 Rec.709 · Gamma 2.4 · D65。也可直接从「描述文件」选择已安装的 RGB ICC。对无法识别参数的外部文件，先选择色彩空间即可切换到自定模式。

直接镜像只对输出画面做色彩转换，选择系统默认时使用 sRGB，不会更改来源屏幕的描述文件。扩展屏正在输出时，应用会同步到「系统设置 → 显示器 → 映桥 · FrameBridge → 颜色描述文件」。在系统中换文件，映桥也会更新。虚拟屏未开启时，选择会保存在本机，下次开启时生效。只给映桥虚拟屏分配配置文件。测试图直接输出视频码值，不经过桌面色彩管理。监视器本身的输入范围、色域、白点和 Gamma 仍需正确设置。[色彩说明与验证](Docs/色彩与验证.md)

### 延迟

「… → 优先低延迟」默认开启。24 和 30 fps 从两帧开始。50、59.94 和 60 fps 先用三帧预热，稳定后降到两帧。少缓存一帧不会降低画质，但高负载下更容易出现卡顿。多次迟到、丢帧或错过排程时，映桥会自动增加缓冲，最多四帧，恢复稳定后再逐帧降低。若出现黑帧或卡顿，请关闭「优先低延迟」，让 50 fps 及以上的输出至少保留三帧缓冲。切换时扩展屏保持连接。关闭低延迟后，50 fps 及以上从四帧开始，输出稳定约一秒后退到三帧。

鼠标悬停在面板的实测帧率上，可查看本次输出的异常计数。测试图也支持这项检查。「迟到」表示上屏卡回报帧显示较晚，「丢帧」表示上屏卡舍弃了帧，「跳过」表示排程已经错过的输出时隙。丢帧总数包含启动前已排入的帧，这部分如有丢失会单独标明。计数无法直接反映监视器最后显示的像素。[1.0.1 输出记录](Docs/Measurements/playback-101.log)

扩展屏或镜像输出时，把指针停在状态行右侧的实测帧率上，可查看桌面送入帧率、当前缓冲帧数和近期耗时。上屏卡完成的帧数包含重复帧，尤其在多块虚拟屏共存时，桌面送入帧率可能低于输出帧率。耗时从采集回调算到上屏卡回执，不含监视器的显示延迟。画面没有更新时，这个数字会暂时隐藏。拍照法测的是两块屏的相对显示延迟，也会受各自刷新周期和手机快门影响。[0.6 延迟验证](Docs/延迟优化.md) · [0.5 逐行与多屏验证](Docs/逐行与多屏.md)

### 达芬奇切换

**手动切回。** 在映桥里点「达芬奇」，等「上屏卡已释放」后回到项目。手动点击可能会将已经打开的达芬奇带到前台。之后开合映桥菜单栏面板，不会再次把你带回达芬奇。

**项目开着，也能自动来回切。** 想在调色间隙用监视器看桌面，可以按下面三步设置。这个功能默认关闭。

1. 确认达芬奇已能通过这张上屏卡输出项目画面。打开达芬奇的「偏好设置 → 系统 → 视频和音频I/O」，勾选「若Resolve处于空闲状态，停止从视频I/O卡输出图像」并保存。
2. 在映桥中开启「… → 切换时保留扩展屏」，点一次「扩展屏」，等监视器显示桌面。
3. 用 ⌘ Tab 或触控板手势切换前台应用。回到达芬奇，监视器显示项目画面。切到其他应用，等上屏卡空闲后，刚才的扩展桌面会回来。只移动窗口、前台应用没变时不会触发切换。等待期间可以点「取消」。

<img src="Docs/Images/Switching.png" width="354" alt="映桥内的达芬奇切换指南，列出两个开关和首次选择扩展屏的步骤">

达芬奇里的开关会影响**每一次切到其他应用**的操作。需要持续监看时，请保持它关闭。桌面隐藏期间，窗口和指针仍能移到那块屏幕。接着客户监看或录制设备时，先确认恢复后会显示什么。自动恢复适用于独立扩展桌面。做调色判断时，请用达芬奇的原生输出。

**跟随启动和退出。**「… → 随达芬奇启动和退出自动切换」会在达芬奇运行期间把设备留给它，彻底退出后才恢复扩展屏。上面的前后台切换用不到这个选项。手动选择模式会退出自动模式。

### 常见问题

| 现象 | 先检查什么 |
| --- | --- |
| 监视器无信号 | 用 Desktop Video Setup 检查设备，核对线缆和输入，确认设备空闲后用 24 fps 测试图排查。 |
| 测试图正常，桌面没有画面 | 在「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」检查映桥权限。按系统提示重启应用，再选扩展屏或镜像。 |
| 仍在等待镜像 | 核对来源、权限和上屏卡占用情况。无需继续等待时点「取消」。 |
| 切出达芬奇后桌面没回来 | 确认两个开关已开启，先选一次「扩展屏」，再实际切换前台应用。若达芬奇仍在占用设备，需等它释放。希望后台持续监看时，可保存并关闭使用上屏卡的项目或退出达芬奇后再用扩展屏。 |
| 播放中偶尔整屏闪黑 | 关闭「优先低延迟」再观察。关闭后仍有用户报告闪黑。请在重新连接前记录帧率、信号接口与异常计数，再[提交反馈](https://github.com/AriAlex2033/FrameBridge/issues/new/choose)。 |
| 关闭面板后仍在输出 | 右键点菜单栏图标，选择「达芬奇」释放设备，或选择「退出映桥」完全关闭。 |

<!-- /guide:zh -->

[独立阅读](Docs/使用指南.md) · [构建与验证](Docs/使用指南.md#构建与验证) · [更新说明](https://github.com/AriAlex2033/FrameBridge/releases/tag/v1.0.13) · [隐私](Docs/PRIVACY.md) · [反馈问题](https://github.com/AriAlex2033/FrameBridge/issues/new/choose) · [贡献指南](.github/CONTRIBUTING.md) · [报告安全问题](.github/SECURITY.md)

</details>

<p align="center">
  <a href="https://arialex2033.github.io/FrameBridge/FrameBridge-1.0.13-en.pdf"><img src="Docs/site/FrameBridge-1.0.13-en.png" width="780" alt="Connect the UltraStudio over Thunderbolt, install FrameBridge, test for color bars and choose Extend. Click to open the one-page PDF."></a>
</p>

## Full user guide

[Setup](#connect-and-install) · [First picture](#get-your-first-picture) · [Display modes](#choose-a-display-mode) · [Resolve](#switch-to-davinci-resolve) · [Color](#set-the-signal-and-color) · [Latency](#check-motion-and-latency) · [Troubleshooting](#troubleshooting)

<!-- guide:en -->

### Connect and install

You need a Mac with Apple silicon running macOS 26 or later, Blackmagic Desktop Video, an UltraStudio Monitor 3G and a monitor that accepts 1080p over SDI or HDMI. FrameBridge sends SDR video only. Audio stays on the Mac’s selected audio output.

1. Install [Blackmagic Desktop Video](https://www.blackmagicdesign.com/support/family/capture-and-playback). Connect the Mac to the UltraStudio with a Thunderbolt cable, then connect the UltraStudio to the monitor with SDI or HDMI. Select that input on the monitor.
2. Open **Desktop Video Setup** and check that it lists the UltraStudio Monitor 3G. Close any other application using its video output before testing.
3. [Download FrameBridge 1.0.13 for Mac](https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.13/FrameBridge-1.0.13-macOS-arm64.zip). The app in this ZIP is signed with Developer ID and notarized by Apple.
4. Quit any older copy of FrameBridge. Unzip the download, drag **映桥.app** to **Applications**, then open it there. Finder may show the localized name **FrameBridge**. If macOS cannot verify the developer, stop and check that you downloaded the official app package.

<details>
<summary>Optional · Verify the ZIP with SHA-256</summary>

Download the [checksum file](https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.13/FrameBridge-1.0.13-macOS-arm64.zip.sha256) and save it beside the ZIP. Open Terminal in that folder and run the command below. Look for `OK`. If verification fails, stop and download both files again before installing.

```sh
shasum -a 256 -c FrameBridge-1.0.13-macOS-arm64.zip.sha256
```

</details>

To change the app language, choose **… → Language… → English → Done**. In Chinese, choose **… → 语言… → English**. The app remembers your choice. **System Default** follows your preferred languages in macOS.

### Get your first picture

<img src="Docs/Images/Resolve.en.png" width="354" alt="FrameBridge panel in Resolve mode showing Output device released and No output">

FrameBridge starts in **Resolve** mode with the device free. **No output** is expected. A fresh install selects **60 fps** with **Prefer Low Latency** on. Updates preserve saved choices.

**Keep extended desktop between modes** is optional and off by default. Choose **Not Now** to dismiss the tip. **How It Works** opens instructions without changing any setting. You can read them later under **… → Switching with Resolve**.

1. **Check the signal path.** Choose **… → Test Pattern**. Look for color bars, a grayscale ramp and a moving cyan bar. The pattern needs no screen recording permission. Turn **Test Pattern** off when you are ready.
2. **Start the desktop.** Click **Extend**. If prompted, click **Set Up Screen Recording…** and allow FrameBridge in **System Settings → Privacy & Security → Screen & System Audio Recording**. If macOS asks you to reopen the app, do so and click **Extend** again.
3. **Place the desktop.** Choose **… → Arrange Displays…**. In the macOS display arrangement, drag **映桥 · FrameBridge** to the side where the monitor sits. If the monitor is on your left, put its rectangle to the left of the main display. Drag a window through that edge to test the arrangement.
4. **Choose a frame rate.** If your monitor cannot display 1080p60, click the rate at the bottom right and try **1080p24**. Changing the rate can reconnect the virtual display, so set it before arranging project windows.

<img src="Docs/Images/Panel.en.png" width="354" alt="Extend mode showing Extended desktop, a measured rate of 59.97 fps, 1080p SDR and a selected rate of 60 fps">

### Choose a display mode

Click a mode or drag the selector and release it over the mode you want. To cancel a drag, release outside the selector.

| Mode | What happens | When to use it |
| --- | --- | --- |
| **Extend** | FrameBridge creates an independent desktop. | Keep controls on the Mac and move a video window to the monitor. |
| **Mirror** | A menu asks which display to send. The status line shows the source name. | Show the same content on both screens. |
| **Resolve** | FrameBridge releases the UltraStudio and, by default, removes its virtual display. | Return to native monitoring in DaVinci Resolve or stop output. |

**Extend.** FrameBridge saves the relative position of the virtual desktop for each combination of connected displays. To make text and controls larger, choose **… → HiDPI for Extended Display (960 × 540)**. The desktop uses 960 × 540 logical points at 2× scale. The signal remains 1920 × 1080. Enabling or disabling HiDPI reconnects the desktop and may move windows. Switch from Mirror to Extend first.

**Mirror.** Check the display name and dismiss private notifications before selecting it. The monitor shows visible windows, the pointer and notifications. FrameBridge preserves the source aspect ratio and adds black bars if needed. The Mirror menu captures the selected screen directly without creating a virtual display or joining a system mirror group. While Extend is active, you can also change the mirroring assignment of **映桥 · FrameBridge** in macOS Displays settings. To mirror a phone display provided by More Display, explicitly select it in FrameBridge’s **Mirror** menu.

**Other displays.** When possible, FrameBridge keeps a connected display’s existing signal format as the virtual desktop comes online. To reduce repeated reconnections, enable **… → Keep extended desktop between modes** and use Extend once. Mirror and Resolve can then reuse the same desktop when you switch back. The pointer and windows can still enter that desktop while it is out of view. This option is off by default. Turn it off, put your Mac to sleep or quit FrameBridge to remove an idle desktop. Adding, removing or changing a display mode can still cause a brief interruption.

> **Waiting to mirror** means the selected display may go live when the device or permission becomes available. Click **Cancel** in the panel or right-click the menu bar icon and choose **Cancel pending mirroring** to prevent that. If the source disconnects, select it again after reconnecting.

#### Switch to DaVinci Resolve

**One click.** Choose **Resolve** in FrameBridge. Wait for **Output device released**, then return to your project. A manual click can bring a running Resolve to the front. Opening the menu bar panel again leaves the current app alone.

**Switch with a project open (optional).** Keep a window on the extended desktop while you grade. Bring Resolve to the front for native monitoring. Switch to another app to see the same desktop again.

1. Check that Resolve can already send your project to the UltraStudio. In **DaVinci Resolve → Preferences → System → Video and Audio I/O**, enable **Release video device when not in focus** and save.
2. In FrameBridge, enable **… → Keep extended desktop between modes**. Click **Extend** once and wait for your desktop to appear on the monitor.
3. Switch to Resolve and back with **⌘ Tab** or swipe between full-screen apps. The frontmost app must change. FrameBridge resumes the extended desktop once the UltraStudio is free. If it is still busy, check the Resolve preference and any other app using the device. You can cancel a pending request in the panel.

<img src="Docs/Images/Switching.en.png" width="354" alt="Switching with Resolve guide in FrameBridge showing the two settings and when to choose Extend">

The Resolve preference affects **every** switch to another app. Leave it off if you need continuous project monitoring. While the desktop is hidden, windows and the pointer can still move onto it. Check what will be visible before switching away, especially if a client or recorder receives the feed. This setup restores an independent extended desktop only. For color decisions, use Resolve’s native output.

**Switch on launch and quit.** The separate **… → Switch automatically with Resolve** option reserves the device while Resolve is running and restores Extend when it quits. Leave it off for the workflow above. Choosing a mode manually ends launch-based switching. FrameBridge starts with the device free on its next launch.

### Use the menu bar and full screen

- **Hide or move the panel.** Click the menu bar icon to open the panel and click again to hide it. **×** also hides it. Output continues. Drag the title or device icon to move the panel.
- **Use shortcuts.** Right-click or Control-click the menu bar icon to switch modes, choose a mirror source, change latency or automatic switching, or quit. To release the device and close the app, choose **Quit FrameBridge**.
- **Hide the menu bar in full screen.** Open **… → Menu Bar in Full Screen…** and enable **Automatically Hide in Full Screen**. Enter macOS full screen with the window’s green button. Move the pointer to the very top edge to reveal the menu bar. Close open menus and move away from the menu area to hide it again.

The full-screen switch changes a macOS preference for **all displays** under your user account. It persists after FrameBridge quits. Turn it back off there to undo the change. If the bar stays visible, choose **Reload Menu Bar…** when available and confirm. Open menus close and the menu bar briefly disappears on all displays. Enter full screen again. Each app controls its own toolbars.

### Set the signal and color

The bottom-right menu offers **1080p24, 1080p30, 1080p50, 1080p59.94 and 1080p60**. For SDI at 50 fps or above, FrameBridge requests 3G-SDI Level A while it owns the device. It releases this temporary configuration when output stops.

Hover over **1080p SDR** at the bottom left to check the driver’s reported format or the hardware clock check. Use the monitor’s own input information to confirm the signal it receives.

<img src="Docs/Images/ColorOptions.en.png" width="354" alt="Color Settings showing a custom Rec.709 profile, Gamma 2.4, white point D65 and the Reset 709 button">

1. Click the color button at the bottom of the panel or choose **… → Color Settings…**.
2. Choose **Color Space** first. FrameBridge loads its suggested **Gamma** and **White Point**, which you can then adjust. Alternatively, choose an installed RGB ICC profile under **Profile**.
3. Match the monitor’s input range, gamut, gamma and white point. The default is **Rec.709 · Gamma 2.4 · D65** with 8-bit video-range Y′CbCr 4:2:2 output. Click **Reset 709** to return to these color settings.

Direct mirroring applies the selected profile to the output only and leaves the source unchanged. The default system profile for direct mirroring is sRGB. During Extend, the virtual display profile syncs with macOS Displays settings. FrameBridge only assigns a profile to its own display and saves changes made while it is disconnected. The test pattern bypasses desktop color management.

### Check motion and latency

**… → Prefer Low Latency** is on by default. At 50 fps or above, the buffer starts at three frames and can drop to two when stable. Turning this option off starts at four frames and settles at three. You can change it without disconnecting the desktop. At 24 and 30 fps the initial buffer is two frames.

Hover over the **measured fps** on the status line to inspect the current session. The bottom-right rate is the requested signal rate. The device can repeat frames while the desktop is idle, so the measured output rate may exceed the rate of new desktop images.

| Counter | Meaning |
| --- | --- |
| **Late** | The device reported a frame displayed late. |
| **Dropped** | The device discarded a frame. The startup count is included in the total. |
| **Skipped** | FrameBridge missed an output time slot. |

These counters also work with **Test Pattern**. They reset when output restarts. The timing estimate runs from capture to device confirmation and excludes the monitor’s display delay.

**Measure the difference between screens.** Start **Extend**, choose **… → Dual-Display Latency Test…**, then photograph both timers in the same shot at about the same height. Subtract the monitor reading from the main display reading. For example, 113,459 ms − 113,359 ms gives **100 ms** of relative delay. Take five photographs and use the median to reduce the effect of refresh timing and camera exposure. Choose **End Test** or press **Esc** to close both timers.

### Troubleshooting

| Symptom | Try this |
| --- | --- |
| **No device detected** | Check the Thunderbolt cable and Desktop Video Setup. Reopen FrameBridge after installing the driver, then choose **… → Refresh Device Status**. |
| **Test Pattern works, desktop stays blank** | Check screen recording permission, reopen FrameBridge and select **Extend** or reselect the mirror source. |
| **No signal at higher rates** | Try **1080p24**. Check the selected monitor input and supported formats. For high-rate SDI, check Level A support. |
| **Occasional black flashes or stutter** | Turn off **Prefer Low Latency** and repeat the same playback. Playback flashes may still occur. Note the frame rate, cable type, monitor format and session counters. The counters alone cannot confirm what appeared on the monitor. |
| **Desktop stays hidden after leaving Resolve** | Verify both settings above, select **Extend** once and switch to a different app. Resolve must release the device. To keep monitoring in the background, leave its release setting off and close the project or quit Resolve before using Extend. |
| **Resolve cannot initialize video output** | Click **Resolve** in FrameBridge, wait for release and return to Resolve. If needed, save your work and reopen the project. |
| **Extend fails after a macOS upgrade** | FrameBridge uses a nonpublic virtual display interface. Check for a compatible release and include the macOS version in any report. |

When reporting an issue, include the app version shown at the bottom of **…**, your macOS and Desktop Video versions and the steps to reproduce it. Remove personal paths, notifications, project content and device identifiers from screenshots and logs.

### Privacy and removal

FrameBridge captures the virtual desktop or the display selected for mirroring. It processes frames locally without recording them to disk, uploading them or capturing audio. Equipment on the SDI or HDMI connection can display, record or relay the output. Check the receiving equipment before sharing a display.

To uninstall, restore your preferred full-screen menu bar setting first. Choose **Quit FrameBridge**, revoke its screen recording permission in System Settings, then move the app to the Trash. App preferences and generated ICC profiles in `~/Library/ColorSync/Profiles/FrameBridge/` remain on disk. Check whether other apps or displays use a profile before removing it.

<!-- /guide:en -->

[Standalone guide](Docs/User-Guide.md) · [Privacy](Docs/PRIVACY.md) · [Release notes](https://github.com/AriAlex2033/FrameBridge/releases/tag/v1.0.13)

<details>
<summary>Build from source and contribute · 源码构建与贡献</summary>

Install full Xcode on an Apple silicon Mac. These checks do not require output hardware. The local build uses an ad hoc signature. The [Mac download](https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.13/FrameBridge-1.0.13-macOS-arm64.zip) is Developer ID signed and Apple notarized.

在 Apple 芯片 Mac 上安装完整版 Xcode。以下命令不需要连接上屏卡，本地构建使用临时签名。

~~~sh
python3 Scripts/check-release.py
Scripts/check.sh
Scripts/build.sh
~~~

[Changelog](Docs/CHANGELOG.md) · [Contributing](.github/CONTRIBUTING.md) · [Security](.github/SECURITY.md) · [Third-party notices](NOTICE.md)

</details>

[Report an issue](https://github.com/AriAlex2033/FrameBridge/issues/new/choose) · [GPL-3.0-only](LICENSE) · © 2026 [AlexAri-Zhang Han Zheng](https://github.com/AriAlex2033)
