<p align="center">
  <a href="README.md"><img src="Docs/Images/en-active.svg" alt="English" width="116" height="34"></a>
  <a href="README.zh-CN.md"><img src="Docs/Images/zh.svg" alt="简体中文" width="116" height="34"></a>
</p>

<p align="center"><img src="Design/Preview.png" width="88" alt=""></p>
<h1 align="center">FrameBridge</h1>
<p align="center"><strong>Turn a Blackmagic UltraStudio Monitor 3G into a second Mac desktop.</strong></p>
<p align="center">
  <a href="https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.7/FrameBridge-1.0.7-macOS-arm64.zip"><strong>↓ Download for Mac · 1.0.7</strong></a>　·　
  <a href="Docs/User-Guide.md">User guide</a>　·　
  <a href="https://github.com/AriAlex2033/FrameBridge/releases/tag/v1.0.7">Release notes</a>
</p>

<p align="center">
  <img src="Docs/Images/Panel.en.png" width="354" alt="Extend selected, showing an active desktop at 60 fps">
  <img src="Docs/Images/Resolve.en.png" width="354" alt="Resolve selected, output device released">
</p>

Use the menu bar to move between an extended desktop, a mirror of a selected display and native DaVinci Resolve monitoring. For example, put a script on the SDI monitor while you edit on your Mac, then select **Resolve** to give the output device back to your grading session.

**Requirements** · Apple silicon Mac · macOS 26 or later · [Blackmagic Desktop Video](https://www.blackmagicdesign.com/support/family/capture-and-playback) · UltraStudio Monitor 3G

The panels above show sample states rendered by FrameBridge. First launch starts in Resolve mode at 24 fps with the device free.

## Get a picture on the monitor

1. **Connect the hardware.** Connect your Mac to the UltraStudio over Thunderbolt. Connect the UltraStudio’s SDI or HDMI output to your monitor. Install Desktop Video and check that Desktop Video Setup detects the device.
2. **Install FrameBridge.** Download the [Apple-notarized arm64 ZIP](https://github.com/AriAlex2033/FrameBridge/releases/download/v1.0.7/FrameBridge-1.0.7-macOS-arm64.zip), unzip it and drag the app to Applications. The app may appear as **映桥** in Finder. [Verify the download and follow the full setup guide](Docs/User-Guide.md).
3. **Check the video path.** With the device free and the monitor set to the correct input, choose **… → Test Pattern**. Check for color bars and a moving cyan marker. Select **Resolve** to stop. The pattern needs no screen recording access.
4. **Extend the desktop.** Click **Extend** and allow screen recording when macOS prompts you. If prompted to reopen, relaunch and select **Extend** again. Use **… → Arrange Displays…** to set the position, then drag a window across the matching edge of your Mac display.

## Choose what goes on screen

| Mode | What happens |
| --- | --- |
| **Extend** | Creates a separate desktop. Enable HiDPI to enlarge text and controls while keeping a 1920 × 1080 output. |
| **Mirror** | Select one display. Its visible windows, notifications and pointer go to the monitor. Other aspect ratios are centered with black bars. |
| **Resolve** | Stops the desktop feed, removes the virtual display and releases the device. Choose this before switching back to DaVinci Resolve for color-critical work. |

If mirroring is waiting for a device or permission, check the screen name before reconnecting. FrameBridge retries that source automatically. Use **Cancel** in the panel or **Cancel pending mirroring** in the menu bar's right-click menu to prevent it.

**Switch automatically with Resolve** is available under **…**. FrameBridge releases the device when Resolve starts and restores an extended desktop after Resolve quits. Closing the panel keeps output running. Right-click the menu bar icon to quit.

## Output and limitations

- **Video only.** 1080p SDR at 24, 30, 50, 59.94 or 60 fps. Default color settings are Rec. 709, gamma 2.4 and D65. [Configure color, measure delay and troubleshoot signals](Docs/User-Guide.md).
- **Privacy.** FrameBridge processes frames on the Mac without recording audio, saving footage or sending it to a server. The SDI or HDMI receiver can record the signal. [Permissions and local data](PRIVACY.md).
- **Full screen.** Changing **Automatically Hide in Full Screen** changes the macOS menu bar preference across displays for this user. The change persists after quitting.
- **Occasional black flashes** have been reported even with **Prefer Low Latency** off. Try disabling it and hover over the measured frame rate to check the late, dropped and skipped counts. This issue remains open.
- **Compatibility.** The virtual display uses private macOS interfaces. Recheck compatibility after system upgrades. Support is currently limited to the UltraStudio Monitor 3G.

## Build from source

Install full Xcode on an Apple silicon Mac. From the repository root, run the offline checks and build. No output hardware is required for these commands.

~~~sh
python3 Scripts/check-release.py
Scripts/check.sh
Scripts/build.sh
~~~

The local build is at `Releases/映桥.app` and uses an ad hoc signature by default. The [release ZIP](https://github.com/AriAlex2033/FrameBridge/releases/tag/v1.0.7) uses Developer ID signing and Apple notarization.

## License and support

Copyright © 2026 AlexAri-Zhang Han Zheng. Original code is licensed under [GPL-3.0-only](LICENSE). See [third-party notices](NOTICE.md).

[Report a problem](https://github.com/AriAlex2033/FrameBridge/issues/new/choose) · [Contribute](CONTRIBUTING.md) · [Security](SECURITY.md) · [简体中文](README.zh-CN.md)
