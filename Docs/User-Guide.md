<p align="center">
  <a href="User-Guide.md"><img src="Images/en-active.svg" alt="English" width="116" height="34"></a>
  <a href="使用指南.md"><img src="Images/zh.svg" alt="简体中文" width="116" height="34"></a>
</p>

# FrameBridge user guide

**Version 1.0.14** · [One-page quick start (PDF)](https://arialex2033.github.io/FrameBridge/FrameBridge-1.0.14-en.pdf) · [Project home](../README.md) · [First picture](#get-your-first-picture) · [Display modes](#choose-a-display-mode) · [Troubleshooting](#troubleshooting)

Use an UltraStudio Monitor 3G as a second Mac desktop, show an existing display on a monitor, or give DaVinci Resolve exclusive use of the device. For a first test, you can send color bars without sharing any part of your desktop.

<!-- guide:start -->

## Connect and install

You need a Mac with Apple silicon running macOS 26 or later, Blackmagic Desktop Video, an UltraStudio Monitor 3G and a monitor that accepts 1080p over SDI or HDMI. FrameBridge sends SDR video only. Audio stays on the Mac’s selected audio output.

1. Install [Blackmagic Desktop Video](https://www.blackmagicdesign.com/support/family/capture-and-playback). Connect the Mac to the UltraStudio with a Thunderbolt cable, then connect the UltraStudio to the monitor with SDI or HDMI. Select that input on the monitor.
2. Open **Desktop Video Setup** and check that it lists the UltraStudio Monitor 3G. Close any other application using its video output before testing.
3. [Download FrameBridge 1.0.14 for Mac](https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.14/FrameBridge-1.0.14-macOS-arm64.zip). The app in this ZIP is signed with Developer ID and notarized by Apple.
4. Quit any older copy of FrameBridge. Unzip the download, drag **映桥.app** to **Applications**, then open it there. Finder may show the localized name **FrameBridge**. If macOS cannot verify the developer, stop and check that you downloaded the official app package.

<details>
<summary>Optional · Verify the ZIP with SHA-256</summary>

Download the [checksum file](https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.14/FrameBridge-1.0.14-macOS-arm64.zip.sha256) and save it beside the ZIP. Open Terminal in that folder and run the command below. Look for `OK`. If verification fails, stop and download both files again before installing.

```sh
shasum -a 256 -c FrameBridge-1.0.14-macOS-arm64.zip.sha256
```

</details>

To change the app language, choose **… → Language… → English → Done**. In Chinese, choose **… → 语言… → English**. The app remembers your choice. **System Default** follows your preferred languages in macOS.

## Get your first picture

<img src="Images/Resolve.en.png" width="354" alt="FrameBridge panel in Resolve mode showing Output device released and No output">

FrameBridge starts in **Resolve** mode with the device free. **No output** is expected. A fresh install selects **60 fps** with **Prefer Low Latency** on. Updates preserve saved choices.

**Keep extended desktop between modes** is optional and off by default. Choose **Not Now** to dismiss the tip. **How It Works** opens instructions without changing any setting. You can read them later under **… → Switching with Resolve**.

1. **Check the signal path.** Choose **… → Test Pattern**. Look for color bars, a grayscale ramp and a moving cyan bar. The pattern needs no screen recording permission. Turn **Test Pattern** off when you are ready.
2. **Start the desktop.** Click **Extend**. If prompted, click **Set Up Screen Recording…** and allow FrameBridge in **System Settings → Privacy & Security → Screen & System Audio Recording**. If macOS asks you to reopen the app, do so and click **Extend** again.
3. **Place the desktop.** Choose **… → Arrange Displays…**. In the macOS display arrangement, drag **映桥 · FrameBridge** to the side where the monitor sits. If the monitor is on your left, put its rectangle to the left of the main display. Drag a window through that edge to test the arrangement.
4. **Choose a frame rate.** If your monitor cannot display 1080p60, click the rate at the bottom right and try **1080p24**. Changing the rate can reconnect the virtual display, so set it before arranging project windows.

<img src="Images/Panel.en.png" width="354" alt="Extend mode showing Extended desktop, a measured rate of 59.97 fps, 1080p SDR and a selected rate of 60 fps">

## Choose a display mode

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

### Switch to DaVinci Resolve

**One click.** Choose **Resolve** in FrameBridge. Wait for **Output device released**, then return to your project. A manual click can bring a running Resolve to the front. Opening the menu bar panel again leaves the current app alone.

**Switch with a project open (optional).** Keep a window on the extended desktop while you grade. Bring Resolve to the front for native monitoring. Switch to another app to see the same desktop again.

1. Check that Resolve can already send your project to the UltraStudio. In **DaVinci Resolve → Preferences → System → Video and Audio I/O**, enable **Release video device when not in focus** and save.
2. In FrameBridge, enable **… → Keep extended desktop between modes**. Click **Extend** once and wait for your desktop to appear on the monitor.
3. Switch to Resolve and back with **⌘ Tab** or swipe between full-screen apps. The frontmost app must change. FrameBridge resumes the extended desktop once the UltraStudio is free. If it is still busy, check the Resolve preference and any other app using the device. You can cancel a pending request in the panel.

<img src="Images/Switching.en.png" width="354" alt="Switching with Resolve guide in FrameBridge showing the two settings and when to choose Extend">

The Resolve preference affects **every** switch to another app. Leave it off if you need continuous project monitoring. While the desktop is hidden, windows and the pointer can still move onto it. Check what will be visible before switching away, especially if a client or recorder receives the feed. This setup restores an independent extended desktop only. For color decisions, use Resolve’s native output.

**Switch on launch and quit.** The separate **… → Switch automatically with Resolve** option reserves the device while Resolve is running and restores Extend when it quits. Leave it off for the workflow above. Choosing a mode manually ends launch-based switching. FrameBridge starts with the device free on its next launch.

## Use the menu bar and full screen

- **Hide or move the panel.** Click the menu bar icon to open the panel and click again to hide it. **×** also hides it. Output continues. Drag the title or device icon to move the panel.
- **Use shortcuts.** Right-click or Control-click the menu bar icon to switch modes, choose a mirror source, change latency or automatic switching, or quit. To release the device and close the app, choose **Quit FrameBridge**.
- **Hide the menu bar in full screen.** Open **… → Menu Bar in Full Screen…** and enable **Automatically Hide in Full Screen**. Enter macOS full screen with the window’s green button. Move the pointer to the very top edge to reveal the menu bar. Close open menus and move away from the menu area to hide it again.

The full-screen switch changes a macOS preference for **all displays** under your user account. It persists after FrameBridge quits. Turn it back off there to undo the change. If the bar stays visible, choose **Reload Menu Bar…** when available and confirm. Open menus close and the menu bar briefly disappears on all displays. Enter full screen again. Each app controls its own toolbars.

## Set the signal and color

The bottom-right menu offers **1080p24, 1080p30, 1080p50, 1080p59.94 and 1080p60**. For SDI at 50 fps or above, FrameBridge requests 3G-SDI Level A while it owns the device. It releases this temporary configuration when output stops.

Hover over **1080p SDR** at the bottom left to check the driver’s reported format or the hardware clock check. Use the monitor’s own input information to confirm the signal it receives.

<img src="Images/ColorOptions.en.png" width="354" alt="Color Settings showing a custom Rec.709 profile, Gamma 2.4, white point D65 and the Reset 709 button">

1. Click the color button at the bottom of the panel or choose **… → Color Settings…**.
2. Choose **Color Space** first. FrameBridge loads its suggested **Gamma** and **White Point**, which you can then adjust. Alternatively, choose an installed RGB ICC profile under **Profile**.
3. Match the monitor’s input range, gamut, gamma and white point. The default is **Rec.709 · Gamma 2.4 · D65** with 8-bit video-range Y′CbCr 4:2:2 output. Click **Reset 709** to return to these color settings.

Direct mirroring applies the selected profile to the output only and leaves the source unchanged. The default system profile for direct mirroring is sRGB. During Extend, the virtual display profile syncs with macOS Displays settings. FrameBridge only assigns a profile to its own display and saves changes made while it is disconnected. The test pattern bypasses desktop color management.

## Check motion and latency

**… → Prefer Low Latency** is on by default. At 50 fps or above, the buffer starts at three frames and can drop to two when stable. Turning this option off starts at four frames and settles at three. You can change it without disconnecting the desktop. At 24 and 30 fps the initial buffer is two frames.

Hover over the **measured fps** on the status line to inspect the current session. The bottom-right rate is the requested signal rate. The device can repeat frames while the desktop is idle, so the measured output rate may exceed the rate of new desktop images.

| Counter | Meaning |
| --- | --- |
| **Late** | The device reported a frame displayed late. |
| **Dropped** | The device discarded a frame. The startup count is included in the total. |
| **Skipped** | FrameBridge missed an output time slot. |

These counters also work with **Test Pattern**. They reset when output restarts. The timing estimate runs from capture to device confirmation and excludes the monitor’s display delay.

**Measure the difference between screens.** Start **Extend**, choose **… → Dual-Display Latency Test…**, then photograph both timers in the same shot at about the same height. Subtract the monitor reading from the main display reading. For example, 113,459 ms − 113,359 ms gives **100 ms** of relative delay. Take five photographs and use the median to reduce the effect of refresh timing and camera exposure. Choose **End Test** or press **Esc** to close both timers.

## Troubleshooting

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

## Privacy and removal

FrameBridge captures the virtual desktop or the display selected for mirroring. It processes frames locally without recording them to disk, uploading them or capturing audio. Equipment on the SDI or HDMI connection can display, record or relay the output. Check the receiving equipment before sharing a display.

To uninstall, restore your preferred full-screen menu bar setting first. Choose **Quit FrameBridge**, revoke its screen recording permission in System Settings, then move the app to the Trash. App preferences and generated ICC profiles in `~/Library/ColorSync/Profiles/FrameBridge/` remain on disk. Check whether other apps or displays use a profile before removing it.

<!-- guide:end -->

[Back to project home](../README.md) · [Privacy and local data](PRIVACY.md) · [License](../LICENSE)
