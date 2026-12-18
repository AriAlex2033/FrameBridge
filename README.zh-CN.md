<p align="center">
  <a href="README.md"><img src="Docs/Images/en.svg" alt="English" width="116" height="34"></a>
  <a href="README.zh-CN.md"><img src="Docs/Images/zh-active.svg" alt="简体中文" width="116" height="34"></a>
</p>

<p align="center"><img src="Design/Preview.png" width="88" alt=""></p>
<h1 align="center">映桥 · FrameBridge</h1>
<p align="center"><strong>让接在 UltraStudio Monitor 3G 上的监视器成为 Mac 的第二块桌面。</strong></p>
<p align="center">
  <a href="https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.7/FrameBridge-1.0.7-macOS-arm64.zip"><strong>↓ 下载 Mac 版 · 1.0.7</strong></a>　·　
  <a href="Docs/使用指南.md">使用教程</a>　·　
  <a href="https://github.com/AriAlex2033/FrameBridge/releases/tag/v1.0.7">更新说明</a>
</p>

<p align="center">
  <img src="Docs/Images/Panel.png" width="354" alt="扩展屏正在以 60 fps 输出">
  <img src="Docs/Images/Resolve.png" width="354" alt="达芬奇模式已释放上屏卡">
</p>

映桥让你从菜单栏切换独立桌面、镜像指定屏幕，或把设备交还给 DaVinci Resolve。例如，剪辑时把分镜脚本拖到 SDI 监视器上，调色前点「达芬奇」就能切回原生监看。

**运行条件** · Apple 芯片 Mac · macOS 26 或更高版本 · [Blackmagic Desktop Video](https://www.blackmagicdesign.com/support/family/capture-and-playback) · UltraStudio Monitor 3G

上图用示例数据展示了映桥的两种状态。首次启动默认选择「达芬奇」，帧率为 24 fps，上屏卡保持空闲。

## 让监视器显示第一个窗口

1. **接好设备。** 用雷雳线把 Mac 接到 UltraStudio，再从 SDI 或 HDMI 输出接到监视器。安装 Desktop Video，并在 Desktop Video Setup 中确认能识别上屏卡。
2. **安装映桥。** 下载[通过 Apple 公证的 arm64 安装包](https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.7/FrameBridge-1.0.7-macOS-arm64.zip)，解压后把「映桥.app」拖进「应用程序」。[校验安装包并查看完整教程](Docs/使用指南.md)。
3. **检查信号。** 确认设备空闲并选对监视器输入，点「… → 测试图」。看到彩条和移动的青色短条后，点「达芬奇」停止。测试图无需屏幕录制权限。
4. **启用扩展屏。** 点击「扩展屏」，按提示允许屏幕录制。若 macOS 提示重新打开应用，重开后再点一次「扩展屏」。在「… → 排列显示器…」里摆好屏幕位置，把窗口从主屏对应的边缘拖过去。

## 选择监视器上的内容

| 模式 | 使用方式 |
| --- | --- |
| **扩展屏** | 创建独立桌面。开启 HiDPI 后文字和控件会变大，实际输出仍为 1920 × 1080。 |
| **镜像** | 选择要显示的屏幕。可见窗口、通知和指针都会送到监视器，非 16∶9 画面按比例居中并留黑边。 |
| **达芬奇** | 停止送出桌面、移除虚拟屏并释放上屏卡。返回达芬奇调色前，先选这一项，让达芬奇接管原生监看。 |

如果镜像正在等待设备或授权，请核对目标屏幕名称。条件满足后，映桥会尝试自动连接。点面板的「取消」，或右键点菜单栏图标选「取消等待镜像」，即可阻止本次输出。

在「…」中开启「随达芬奇启动和退出自动切换」后，达芬奇启动时映桥会让出设备，达芬奇完全退出后会恢复扩展屏。关闭面板会保留输出。要退出映桥，请右键点菜单栏图标。

## 输出规格和使用限制

- **只发送视频。** 支持 1080p SDR，帧率为 24、30、50、59.94 或 60 fps。默认使用 Rec.709、Gamma 2.4、D65。[色彩设置、延迟测量和故障排查](Docs/使用指南.md)。
- **隐私。** 画面在 Mac 上处理，不采集音频，不保存或上传画面。SDI 或 HDMI 接收设备可以录制信号。详见[权限与本地数据](PRIVACY.md)。
- **全屏菜单栏。** 更改「全屏时自动隐藏」会改变当前用户所有显示器的 macOS 全屏菜单栏偏好，退出映桥后仍然有效。
- **偶发闪黑。** 可先关闭「优先低延迟」，将指针移到实测帧率上查看迟到、丢帧和跳过计数。关闭后仍有闪黑反馈，尚未确认解决。
- **兼容性。** 虚拟屏依赖非公开的 macOS 显示接口，系统升级后可能需要适配。当前支持 UltraStudio Monitor 3G。

## 从源码构建

在 Apple 芯片 Mac 上安装完整 Xcode，在项目根目录运行以下命令。离线检查和编译无需连接上屏卡。

~~~sh
python3 Scripts/check-release.py
Scripts/check.sh
Scripts/build.sh
~~~

本地应用位于 `Releases/映桥.app`，默认使用临时签名。[正式发布包](https://github.com/AriAlex2033/FrameBridge/releases/tag/v1.0.7) 使用 Developer ID 签名并已通过 Apple 公证。维护者可查看[发布流程](Docs/发布.md)和[实机验收表](Docs/验收.md)。

## 许可与反馈

Copyright © 2026 AlexAri-Zhang Han Zheng。项目原创代码采用 [GPL-3.0-only](LICENSE)，随修改版分发时应按许可向接收者提供对应源码。详见[第三方声明](NOTICE.md)。

[反馈问题](https://github.com/AriAlex2033/FrameBridge/issues/new/choose) · [参与项目](CONTRIBUTING.md) · [安全报告](SECURITY.md) · [版本记录](CHANGELOG.md) · [English](README.md)
