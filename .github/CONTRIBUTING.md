**English** · [简体中文](#参与映桥)

# Contributing to FrameBridge

## Feedback

Search existing issues, then choose **Bug report** or **Feature request**. Find the app version at the bottom of the **…** menu. For brief blackouts, note when they occur and hover over the measured frame rate to copy the counters before restarting output resets them.

Use test patterns or redacted examples. Omit client footage, raw logs, display UUIDs, serial numbers and personal paths. Report unexpected capture or other vulnerabilities [privately](SECURITY.md).

## Local checks

On an Apple silicon Mac with macOS 26 or later and full Xcode, run these commands from the repository root.

```sh
Scripts/check.sh
Scripts/build.sh
```

The checks compile the app and probe and run offline tests, including AppKit checks. They leave video output off. Quit other instances before opening the locally built, ad hoc signed `Releases/映桥.app`.

Hardware tests need Desktop Video and an available UltraStudio Monitor 3G. Test patterns send a real signal and mirroring can expose notifications. Check that no recording or broadcast is in progress before following the [setup instructions](../README.md). Offline results are welcome. Note any untested scenarios.

## Pull requests

- Focus on one issue. Explain the original behavior, steps to reproduce, changes and results. Add a regression test when possible.
- For UI text, check `Sources/FrameBridge/Localization*.swift` and language tests. For permission prompts, check `Resources/*.lproj/InfoPlist.strings`.
- Exclude builds, signing material and unredacted measurements. Document new dependencies, versions and licenses in the [third-party notes](../Docs/第三方.md).

Confirm that you can contribute under [GPL version 3](../LICENSE). Preserve third-party copyright notices.

---

[English](#contributing-to-framebridge) · **简体中文**

# 参与映桥

## 反馈与建议

先搜索已有 Issue，再选「故障反馈」或「功能建议」。面板右上角「…」底部可查看版本。闪黑时优先记录发生阶段和实测帧率提示中的计数，重新开启输出会重置计数。

公开反馈请用测试图或已脱敏的示例。不要附上客户素材、完整诊断日志、显示器 UUID、序列号或含用户名的路径。涉及意外采集或其他漏洞，请按[安全说明](SECURITY.md)处理。

## 本地验证

在 Apple 芯片 Mac 上使用 macOS 26 或更高版本及完整 Xcode。从仓库根目录运行以下命令。

```sh
Scripts/check.sh
Scripts/build.sh
```

`check.sh` 运行独立测试并编译探针和应用，不启动视频输出。部分测试使用 AppKit。要试用构建结果，先退出其他映桥实例，再打开 `Releases/映桥.app`。本地构建默认使用临时签名。

实机输出需要 Blackmagic Desktop Video 和空闲的 UltraStudio Monitor 3G。测试图会实际送出信号，镜像还会显示来源屏幕上的通知。先确认设备未用于录制或直播，再按 [README](../README.zh-CN.md) 选择相关测试。没有硬件也可以提交离线结果，并注明未验证的场景。

## 提交改动

- 每个 PR 聚焦一个问题，说明复现步骤、改动前后差异和验证结果。修复故障时，尽量补充能覆盖原问题的测试。
- 修改界面文案时，同步检查 `Sources/FrameBridge/Localization*.swift` 和相关语言测试。改动权限说明时检查 `Resources/*.lproj/InfoPlist.strings`。
- 避免提交本机产物、签名证书、私钥或未脱敏的测量记录。新增依赖时注明来源、版本和许可，参见[第三方说明](../Docs/第三方.md)。

提交代码前，请确认有权按本项目的 [GPL 第 3 版](../LICENSE) 提交改动。第三方文件保留其原始版权声明。
