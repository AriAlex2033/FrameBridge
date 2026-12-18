<h1 align="center">FrameBridge</h1>
<p align="center">Extend or mirror your Mac through an UltraStudio Monitor 3G, then switch back to DaVinci Resolve with one click.</p>

<p align="center"><a href="https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.7/FrameBridge-1.0.7-macOS-arm64.zip"><img src="Docs/Images/download-en.svg" width="352" alt="Download FrameBridge 1.0.7 for Mac"></a></p>

<p align="center"><a href="https://arialex2033.github.io/FrameBridge/FrameBridge-1.0.7-en.pdf"><strong>Quick start · PDF</strong></a>　·　<a href="https://arialex2033.github.io/FrameBridge/">Website</a>　·　<a href="Docs/User-Guide.md">Full guide</a></p>

<details>
<summary><strong>简体中文 · 在这里展开中文图解</strong></summary>

<p align="center"><strong>用 UltraStudio Monitor 3G 扩展或镜像 Mac 桌面，一键切回达芬奇监看。</strong></p>

<p align="center"><a href="https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.7/FrameBridge-1.0.7-macOS-arm64.zip"><img src="Docs/Images/download-zh.svg" width="352" alt="下载映桥 1.0.7 Mac 版"></a></p>

<p align="center"><a href="https://arialex2033.github.io/FrameBridge/FrameBridge-1.0.7-zh.pdf"><strong>快速上手 · 单页 PDF</strong></a>　·　<a href="https://arialex2033.github.io/FrameBridge/?lang=zh">中文介绍页</a>　·　<a href="Docs/使用指南.md">完整教程</a></p>

<p align="center">
  <a href="https://arialex2033.github.io/FrameBridge/FrameBridge-1.0.7-zh.pdf"><img src="Docs/site/FrameBridge-1.0.7-zh.png" width="780" alt="用雷雳线连接上屏卡，接好监视器，安装映桥，检查测试图，再选扩展屏并允许屏幕录制。"></a>
</p>

需要 Apple 芯片 Mac、macOS 26 及以上版本和 [Blackmagic Desktop Video](https://www.blackmagicdesign.com/support/family/capture-and-playback)。仅输出 1080p SDR 视频。首次打开默认是「达芬奇」待机，图中 60 fps 为示例，首次启动为 24 fps。即使关闭「优先低延迟」，仍有偶发闪黑反馈。

[更新说明](https://github.com/AriAlex2033/FrameBridge/releases/tag/v1.0.7) · [隐私](Docs/PRIVACY.md) · [反馈问题](https://github.com/AriAlex2033/FrameBridge/issues/new/choose) · [贡献指南](.github/CONTRIBUTING.md) · [报告安全问题](.github/SECURITY.md)

</details>

<p align="center">
  <a href="https://arialex2033.github.io/FrameBridge/FrameBridge-1.0.7-en.pdf"><img src="Docs/site/FrameBridge-1.0.7-en.png" width="780" alt="Connect the UltraStudio over Thunderbolt, install FrameBridge, test for color bars and choose Extend. Click to open the one-page PDF."></a>
</p>

**Requirements** · Apple silicon, macOS 26 or later and [Blackmagic Desktop Video](https://www.blackmagicdesign.com/support/family/capture-and-playback). The app starts in Resolve mode with the device free. The guide illustrates 60 fps. The initial setting is 24 fps.

**Output** · 1080p SDR video only. Occasional black flashes have been reported even with Prefer Low Latency off. [Setup and troubleshooting](Docs/User-Guide.md) · [Privacy](Docs/PRIVACY.md) · [Release notes](https://github.com/AriAlex2033/FrameBridge/releases/tag/v1.0.7)

<details>
<summary>Build from source and contribute · 源码构建与贡献</summary>

Install full Xcode on an Apple silicon Mac. These checks do not require output hardware. The local build uses an ad hoc signature. The [Mac download](https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.7/FrameBridge-1.0.7-macOS-arm64.zip) is Developer ID signed and Apple notarized.

在 Apple 芯片 Mac 上安装完整版 Xcode。以下命令不需要连接上屏卡，本地构建使用临时签名。

~~~sh
python3 Scripts/check-release.py
Scripts/check.sh
Scripts/build.sh
~~~

[Changelog](Docs/CHANGELOG.md) · [Contributing](.github/CONTRIBUTING.md) · [Security](.github/SECURITY.md) · [Third-party notices](NOTICE.md)

</details>

[Report an issue](https://github.com/AriAlex2033/FrameBridge/issues/new/choose) · [GPL-3.0-only](LICENSE) · © 2026 [AlexAri-Zhang Han Zheng](https://github.com/AriAlex2033)
