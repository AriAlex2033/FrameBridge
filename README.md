# 映桥 · FrameBridge

**把 UltraStudio Monitor 3G 接成 Mac 的独立扩展屏，也能镜像指定屏幕。** 在菜单栏切换来源，或把上屏卡交还给 DaVinci Resolve。

**1.0.7**　·　Apple Silicon　·　macOS 26+　·　1080p SDR　·　GPL-3.0-only

[使用指南](Docs/使用指南.md) · [版本记录](CHANGELOG.md) · [权限与隐私](PRIVACY.md) · [问题反馈](CONTRIBUTING.md)

<p>
  <img src="Docs/Images/Panel.png" width="354" alt="扩展屏输出中的主面板">
  <img src="Docs/Images/Resolve.png" width="354" alt="达芬奇模式下已释放上屏卡">
</p>

上图为使用固定示例数据渲染的 1.0.7 面板。两个状态分别表示映桥正在输出、上屏卡已释放。

## 接线与安装

\`\`\`text
Apple 芯片 Mac ── Thunderbolt ── UltraStudio Monitor 3G ── SDI 或 HDMI ── 监视器
\`\`\`

1. 安装 [Blackmagic Desktop Video](https://www.blackmagicdesign.com/support/family/capture-and-playback)，连接设备，在 Desktop Video Setup 中确认能识别上屏卡。
2. 从仓库的 **Releases** 页面下载对应版本的 macOS arm64 安装包和同名校验文件。核对发行说明中的签名与公证状态，解压后将「映桥.app」拖入「应用程序」。若暂时没有发行包，可按下文自行构建。
3. 首次启动默认将设备留给达芬奇。确认设备空闲后，点「… → 测试图」检查监视器输入，再关闭测试图。
4. 选择「扩展屏」，按系统提示允许屏幕录制。如 macOS 要求重启应用，请重开后再次选「扩展屏」。用「… → 排列显示器」调整屏幕位置。

## 选择工作模式

| 操作 | 效果 |
| --- | --- |
| 扩展屏 | 创建独立桌面，将窗口拖到监视器上使用。可以开启 960 × 540 HiDPI。 |
| 镜像 | 从列表选择来源。画面包含该屏可见的窗口、指针和通知。 |
| 达芬奇 | 停止映桥输出并释放上屏卡。专业调色请用达芬奇原生监看。 |
| 随达芬奇启动和退出自动切换 | 从「…」启用。达芬奇启动时让出上屏卡，退出后恢复扩展屏。 |

**等待镜像时请核对屏幕名称。** 设备恢复或授权完成后，映桥会尝试输出所选屏幕。可在面板点「取消」，或右键菜单栏图标选择「取消等待镜像」。

关闭面板会保留菜单栏图标，输出仍会继续。要完全停止，请点「达芬奇」或右键选择「退出映桥」。手动开启「全屏时自动隐藏」会改变当前用户在所有显示器上的 macOS 全屏偏好，退出后仍然有效。

## 信号与色彩

<img src="Docs/Images/ColorOptions.png" width="354" alt="色彩设置示例，Rec.709、Gamma 2.4、D65">

- 输出为 1920 × 1080 SDR，支持 24、30、50、59.94 和 60 fps。默认 24 fps，默认色彩为 Rec.709、Gamma 2.4、D65。
- 本版只发送视频。应用在本机处理画面，不采集音频，不保存或上传画面。
- 悬停实测帧率可看本次迟到、丢帧和跳过计数。若偶发闪黑或卡顿，可先关闭「优先低延迟」再观察。监视器是否闪黑仍需看实际画面。
- 虚拟屏依赖非公开的 macOS 显示接口，升级系统后可能需要适配。当前支持范围为 UltraStudio Monitor 3G。详见[使用限制与测试记录](Docs/实测.md)。

## 本地构建

使用完整 Xcode 和 Apple 芯片 Mac。在项目根目录运行以下命令。离线回归不要求连接视频设备。

\`\`\`sh
python3 Scripts/check-release.py
Scripts/check.sh
Scripts/build.sh
\`\`\`

本地应用位于 \`Releases/映桥.app\`，默认使用临时签名。维护者可查看[签名与发布流程](Docs/发布.md)和[实机验收表](Docs/验收.md)。

## 许可与反馈

Copyright © 2026 AlexAri-Zhang Han Zheng。项目原创代码采用 [GNU GPL 第 3 版](LICENSE)。分发修改版时需要按许可向接收者提供对应源码。第三方声明见 [NOTICE](NOTICE.md) 与[依赖说明](Docs/第三方.md)。

[参与项目](CONTRIBUTING.md) · [报告安全问题](SECURITY.md) · [色彩验证](Docs/色彩与验证.md)
