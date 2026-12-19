#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p .build/field
xcrun swiftc Sources/FrameBridge/Shutdown.swift Tests/ShutdownTests.swift -o .build/field/shutdown
.build/field/shutdown
xcrun swiftc Sources/FrameBridge/Localization*.swift Sources/FrameBridge/Status{Menu,Panel}.swift Tests/StatusMenuTests.swift -o .build/field/status-menu
.build/field/status-menu
xcrun swiftc Sources/FrameBridge/FullScreenMenuBar.swift Tests/FullScreenMenuBarTests.swift -o .build/field/full-screen-menu-bar
.build/field/full-screen-menu-bar
xcrun swiftc Sources/FrameBridge/HeaderGlass.swift Tests/HeaderMotionTests.swift -o .build/field/header-motion
.build/field/header-motion
xcrun swiftc Sources/FrameBridge/ModeTrack.swift Tests/ModeTrackTests.swift -o .build/field/mode-track
.build/field/mode-track
xcrun swiftc Sources/FrameBridge/Localization*.swift Tests/Language.swift -o .build/field/language
.build/field/language
xcrun swiftc Sources/FrameBridge/Localization*.swift Sources/FrameBridge/{Routing,OutputPresentation}.swift Tests/Rules.swift -o .build/field/routing
.build/field/routing
D=.build/field
echo "module VirtualDesktop { header \"$PWD/Sources/VirtualDesktop/include/VirtualDesktop.h\" export * }" > "$D/VirtualDesktop.modulemap"
xcrun clang -O2 -fobjc-arc -ISources/VirtualDesktop/include -c Sources/VirtualDesktop/VirtualDesktop.m -o "$D/Desktop.o"
xcrun swiftc -swift-version 5 -Xcc -fmodule-map-file="$D/VirtualDesktop.modulemap" \
    Sources/FrameBridge/{Arrangement,Mirror,DisplayICC,DisplayColor,DesktopSource}.swift "Tests/MirrorReuse.swift" "$D/Desktop.o" -framework ColorSync -framework CoreImage -o "$D/MirrorReuse"
"$D/MirrorReuse"
xcrun swiftc -swift-version 5 Sources/FrameBridge/DisplayICC.swift Tests/ColorProfiles.swift -o .build/field/ColorProfiles
.build/field/ColorProfiles
xcrun clang++ -std=c++17 -O2 -Wall -Wextra -Werror -ISources/Hardware/include Tests/VideoLevels.cpp \
    -framework Accelerate -framework CoreVideo -framework CoreFoundation -o .build/field/VideoLevels
.build/field/VideoLevels
xcrun clang++ -std=c++17 -O2 -Wall -Wextra -Werror -ISources/Hardware/include Tests/PlaybackTiming.cpp \
    -framework Accelerate -framework CoreVideo -framework CoreFoundation -framework CoreMedia -o .build/field/PlaybackTiming
.build/field/PlaybackTiming
xcrun clang++ -std=c++17 -O2 -Wall -Wextra -Werror -ISources/Hardware/include Tests/Progressive.cpp \
    -framework Accelerate -framework CoreVideo -framework CoreFoundation -o .build/field/Progressive
.build/field/Progressive
xcrun swift build -c release --product Probe
xcrun swift build -c release --product FrameBridge
plutil -lint Info.plist
