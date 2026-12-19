**English** · [简体中文](#映桥的权限与本地数据)

# Privacy and permissions

FrameBridge processes video on your Mac and sends it to the output device through Blackmagic Desktop Video. It requires no account, uploads no frames or analytics and saves no captured images or videos. Check what is connected to SDI or HDMI, as receivers can display, forward or record the signal.

## Screen capture

- FrameBridge starts in Resolve mode with capture off and the device released. The built-in test pattern needs no screen recording access. **Closing the panel keeps active output running.**
- Extend and Mirror require Screen & System Audio Recording permission. ScreenCaptureKit lists displays and captures the virtual display or chosen source, including visible windows, notifications, menu bar and pointer. Audio and microphone capture are disabled. If the virtual display cannot be matched normally, FrameBridge can capture its verified bounds in memory.
- A pending mirror request can connect when access or hardware becomes available. Cancel it in the panel or menu bar menu to prevent output. Verify the monitor after changing sources in the app or macOS. Mirroring a phone display requires explicitly selecting it in FrameBridge.
- FrameBridge observes which app is active, whether Resolve is running, display changes and sleep events. With the optional desktop retention setting on, a previously active extended desktop can go live when you switch away from Resolve and it releases the device. Launch-based switching can restore it when Resolve quits. The app does not read Resolve projects.

## Local settings

| Location | Data |
| --- | --- |
| User preferences in `com.arimac.FrameBridge` | Language, panel position, first-run hints, frame rate, HiDPI, latency preference, color settings or ICC path, desktop retention, arrangements and signal settings keyed by display UUIDs. |
| `~/Library/ColorSync/Profiles/FrameBridge/` | Generated ICC profiles. FrameBridge reads installed RGB profiles and assigns profiles only to its virtual display. |
| macOS display configuration | When compatible, FrameBridge can save the existing external signal format for the layout with the virtual display. The choice can persist after you quit. |
| macOS full-screen menu bar preference | Changing auto-hide affects all displays for this user and persists after quitting. Reloading the menu bar briefly hides it for this session. |

Initial settings follow the system language and select 1080p60, HiDPI off, low latency on, desktop retention off, Rec.709, Gamma 2.4 and D65. Automatic switching and mirror sources do not carry over to the next launch.

## Stop and uninstall

1. Restore your previous menu bar setting if needed. Before removing generated profiles, switch to the system default in color settings with the virtual display connected.
2. Right-click the menu bar icon and quit FrameBridge. Revoke access in **System Settings → Privacy & Security → Screen & System Audio Recording**, then move the app to the Trash.
3. Optionally run `defaults delete com.arimac.FrameBridge` after quitting to erase app preferences, including all saved arrangements. Remove generated `FB4_*.icc` files from the folder above only if unused elsewhere. Keep personal profiles and shared Desktop Video drivers.

Redact notifications, paths and device identifiers before sharing anything on GitHub. See [Security](../.github/SECURITY.md) for private reports.

---

[English](#privacy-and-permissions) · **简体中文**

# 映桥的权限与本地数据

映桥在 Mac 上处理画面，借助 Blackmagic Desktop Video 将视频送到上屏卡。应用不要求账号，不上传画面或使用统计，不把采集帧保存为图片或视频。连接到 SDI 或 HDMI 的设备可以显示、转发或录制信号，请先确认接收端。

## 何时采集

- 启动时默认选择「达芬奇」，不开始采集或占用视频输出。测试图由应用生成，无需屏幕录制权限。关闭面板后映桥仍在菜单栏运行，原有输出会继续。
- 扩展屏和镜像需要 macOS 的「屏幕与系统音频录制」权限。应用通过 ScreenCaptureKit 获取显示器列表并采集映桥虚拟屏或镜像来源。采集包括可见的菜单栏、窗口、指针和通知，关闭了系统音频和麦克风采集。遇到虚拟显示器匹配异常时，可按核验过的屏幕边界在内存中取图。
- 等待设备或授权时，面板与菜单会标出待镜像的来源。恢复后会尝试连接该屏。点「取消」或「取消等待镜像」可阻止这次输出。
- 从面板或系统显示器设置更改镜像来源会改变输出内容。镜像「拓屏」手机屏需在映桥中明确选择。切换来源时请核对监视器上的画面。
- 映桥观察前台应用、达芬奇运行状态、显示器变化和系统睡眠等事件。开启「切换时保留扩展屏」并用过扩展桌面后，切出达芬奇且上屏卡空闲时，桌面可能重新出现在监视器上。选择跟随达芬奇启动和退出时，完全退出达芬奇后可能恢复扩展屏。映桥不需要读取达芬奇项目。

## 保存哪些设置

| 位置 | 内容与用途 |
| --- | --- |
| 当前用户的应用偏好 `com.arimac.FrameBridge` | 语言、面板位置、首次提示状态、输出帧率、HiDPI、优先低延迟、色彩参数或已选 ICC 文件路径，是否保留扩展屏，以及按显示器 UUID 组合保存的相对排列、坐标和信号格式信息。 |
| `~/Library/ColorSync/Profiles/FrameBridge/` | 根据色彩参数生成的 ICC 描述文件。映桥可读取系统已安装的 RGB 描述文件，仅为自身的虚拟屏分配配置。 |
| macOS 显示器配置 | 格式兼容时，映桥可为接入虚拟屏后的组合保存外屏原有的信号格式，退出后仍可能保留。 |
| macOS 全屏菜单栏偏好 | 手动切换「全屏时自动隐藏」会影响当前用户的所有显示器，退出后仍生效。确认「重新载入菜单栏」会让当前登录会话的菜单栏短暂消失。 |

首次使用默认跟随系统语言，预选 1080p60，HiDPI 关闭，优先低延迟开启，切换时保留扩展屏关闭，色彩为 Rec.709、Gamma 2.4、D65。自动切换和镜像来源不会作为下次启动模式保存。

## 停止与卸载

1. 如需撤销对全屏菜单栏的改动，先将该开关调回原值。若要清理生成的 ICC 文件，可在虚拟屏连接时先把「色彩设置 → 描述文件」切到「映桥 · FrameBridge（系统默认）」。
2. 右键点击菜单栏图标，选择「退出映桥」。在「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」中关闭映桥权限，再将「映桥.app」移到废纸篓。
3. 如需同时清除应用偏好，退出后在终端执行 `defaults delete com.arimac.FrameBridge`。这会重置上表中的应用偏好，包含所有已保存的排列。确认其他应用或显示器不再使用后，可移除上述目录中映桥生成的 `FB4_*.icc` 文件。请保留自己的描述文件和其他软件共用的 Desktop Video 驱动。

主动提交到 GitHub 的反馈和附件由提交者选择。公开前请遮挡通知、文件路径和设备标识。疑似泄露请参阅[安全说明](../.github/SECURITY.md)。
