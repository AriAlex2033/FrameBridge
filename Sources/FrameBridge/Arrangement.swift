import ColorSync
import CoreGraphics
import Foundation
import VirtualDesktop

/// macOS can keep the exact same display mode and still retrain a physical
/// link. Keep its negotiated signal separate from the desktop's ICC profile.
struct ExternalSignal: Equatable {
    let format: FBOutputFormat
    let isDefault: Bool

    static func read(_ id: CGDirectDisplayID, _ mode: Int32?) -> Self? {
        var value = FBOutputChoice()
        guard let mode, FBReadOutputChoice(id, mode, &value) else { return nil }
        return Self(format: value.active, isDefault: value.isDefault)
    }

    var signature: String {
        "\(format.bitDepth)-\(format.range)-\(format.transfer)-\(format.encoding)"
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.format.bitDepth == rhs.format.bitDepth && lhs.format.range == rhs.format.range &&
        lhs.format.transfer == rhs.format.transfer && lhs.format.encoding == rhs.format.encoding
    }

    enum Action { case skip, remember, restore }
    static func action(before: [CGDirectDisplayID: Self], now: [CGDirectDisplayID: Self],
                       remembered: Bool) -> Action {
        // Never toggle HDR, guess a missing choice, or fix only half a group.
        guard !before.isEmpty, before.keys == now.keys,
              before.allSatisfy({ now[$0.key]?.format.transfer == $0.value.format.transfer })
        else { return .skip }
        if now != before { return .restore }
        return !remembered && before.values.contains { !$0.isDefault } ? .remember : .skip
    }
}

/// Keep a separate position for each set of connected displays. The indices
/// assigned by WindowServer change across launches. Persist UUIDs and edges.
actor Arrangement {
    private enum Side: String, Codable { case left, right, above, below }
    private struct Position: Codable, Equatable {
        let origin: CGPoint
        let anchor: String
        let side: Side
        let offset: CGFloat

        func placed(nextTo rect: CGRect, size: CGSize) -> CGPoint {
            switch side {
            case .left: return CGPoint(x: rect.minX - size.width, y: rect.minY + offset)
            case .right: return CGPoint(x: rect.maxX, y: rect.minY + offset)
            case .above: return CGPoint(x: rect.minX + offset, y: rect.minY - size.height)
            case .below: return CGPoint(x: rect.minX + offset, y: rect.maxY)
            }
        }
    }

    private struct Board {
        let others: [(id: String, rect: CGRect)]
        let key: String
        let own: CGRect

        init?(_ screen: CGDirectDisplayID) {
            guard FBDesktopIsExtended(screen) else { return nil }
            var count: UInt32 = 0
            guard CGGetActiveDisplayList(0, nil, &count) == .success, count >= 2 else { return nil }
            var list = Array(repeating: CGDirectDisplayID(0), count: Int(count))
            guard CGGetActiveDisplayList(count, &list, &count) == .success else { return nil }
            let ids = list.prefix(Int(count)).filter { $0 != screen }
            guard !ids.isEmpty else { return nil }
            others = ids.compactMap {
                guard let uuid = CGDisplayCreateUUIDFromDisplayID($0)?.takeRetainedValue() else { return nil }
                return (CFUUIDCreateString(nil, uuid) as String, CGDisplayBounds($0))
            }
            guard others.count == ids.count else { return nil }
            key = "screenOrigin.v1." + others.map(\.id).sorted().joined(separator: ".")
            own = CGDisplayBounds(screen)
        }

        // Require a real shared edge, so the pointer can always reach the screen.
        func position(_ origin: CGPoint) -> Position? {
            let r = CGRect(origin: origin, size: own.size)
            guard !r.isEmpty, !others.contains(where: { !$0.rect.intersection(r).isEmpty }) else { return nil }
            var best: Position?
            var length: CGFloat = 0
            for (id, frame) in others {
                let height = min(frame.maxY, r.maxY) - max(frame.minY, r.minY)
                let width = min(frame.maxX, r.maxX) - max(frame.minX, r.minX)
                if height > length, r.maxX == frame.minX || r.minX == frame.maxX {
                    best = Position(origin: origin, anchor: id, side: r.maxX == frame.minX ? .left : .right,
                                    offset: r.minY - frame.minY)
                    length = height
                }
                if width > length, r.maxY == frame.minY || r.minY == frame.maxY {
                    best = Position(origin: origin, anchor: id, side: r.maxY == frame.minY ? .above : .below,
                                    offset: r.minX - frame.minX)
                    length = width
                }
            }
            return best
        }

        func destination(_ saved: Position?) -> CGPoint? {
            guard let saved, let anchor = others.first(where: { $0.id == saved.anchor }) else { return nil }
            let relative = saved.placed(nextTo: anchor.rect, size: own.size)
            return [relative, saved.origin].first { position($0) != nil }
        }
    }

    private let defaults: UserDefaults
    private var activeKey: String?
    private var last: Position?
    private var lastOrigin: CGPoint?
    private var lastCheck: TimeInterval = 0
    private var restoring = false
    private var beforeAttach: [CGDirectDisplayID: Peer]?
    private var signals = [CGDirectDisplayID: ExternalSignal]()
    private var attachedAt: TimeInterval = 0

    init(defaults: UserDefaults) { self.defaults = defaults }

    struct Peer: Equatable {
        let uuid: CFUUID
        let primary: Bool
        let mode: Int32?
        let raster: CGSize
        let refresh: Double
        var frame: CGRect

        static func snapshot(excluding sink: CGDirectDisplayID = 0) -> [CGDirectDisplayID: Peer]? {
            var ids = [CGDirectDisplayID](repeating: 0, count: 64)
            var count: UInt32 = 0
            guard CGGetOnlineDisplayList(64, &ids, &count) == .success, count > 0, count < 64 else { return nil }
            var result = [CGDirectDisplayID: Peer]()
            for id in ids.prefix(Int(count)) where id != sink {
                let rect = CGDisplayBounds(id)
                guard !FBDesktopIsOwned(id), CGDisplayIsActive(id) != 0,
                      CGDisplayIsInMirrorSet(id) == 0, CGDisplayIsInHWMirrorSet(id) == 0,
                      CGDisplayMirrorsDisplay(id) == 0, !rect.isEmpty, !rect.isInfinite,
                      !result.values.contains(where: { !$0.frame.intersection(rect).isEmpty }),
                      let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return nil }
                // Quartz temporarily returns nil for an existing phone's
                // mode when a second virtual screen comes online. Its UUID,
                // serial, activity and full logical bounds remain available.
                let mode = MirrorSelection.isPhone(id) ? nil : CGDisplayCopyDisplayMode(id)
                guard mode != nil || MirrorSelection.isPhone(id) else { return nil }
                result[id] = Peer(uuid: uuid, primary: CGDisplayIsMain(id) != 0,
                                  mode: mode?.ioDisplayModeID,
                                  raster: CGSize(width: mode?.pixelWidth ?? 0, height: mode?.pixelHeight ?? 0),
                                  refresh: mode?.refreshRate ?? 0, frame: rect)
            }
            return result
        }
    }

    private func readSignals(_ peers: [CGDirectDisplayID: Peer]) -> [CGDirectDisplayID: ExternalSignal] {
        var result = [CGDirectDisplayID: ExternalSignal]()
        for (id, peer) in peers { result[id] = ExternalSignal.read(id, peer.mode) }
        return result
    }

    func willAttach() -> Bool {
        attachedAt = ProcessInfo.processInfo.systemUptime
        beforeAttach = Peer.snapshot()
        signals = readSignals(beforeAttach ?? [:])
        return signals.values.contains { !$0.isDefault }
    }

    private func savedPosition(_ board: Board) -> Position? {
        defaults.data(forKey: board.key).flatMap { try? JSONDecoder().decode(Position.self, from: $0) }
    }

    func didAttach(_ screen: FBVirtualDesktop) {
        defer { beforeAttach = nil; signals = [:] }
        let id = screen.displayID
        guard let before = beforeAttach, FBDesktopIsExtended(id),
              ProcessInfo.processInfo.systemUptime - attachedAt < 2.0 else { return }
        restorePhone(id, before: before)
        guard !signals.isEmpty, let board = Board(id), Peer.snapshot(excluding: id) == before,
              let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return }

        let key = "signal.v1." + (CFUUIDCreateString(nil, uuid) as String) + "." + board.key
        let signature = signals.compactMap { display, signal -> String? in
            guard let peer = before[display], let mode = peer.mode else { return nil }
            return "\(CFUUIDCreateString(nil, peer.uuid) as String):\(mode):\(signal.signature)"
        }.sorted().joined(separator: ",")
        let current = readSignals(before)
        let action = ExternalSignal.action(before: signals, now: current,
                                           remembered: defaults.string(forKey: key) == signature)
        guard action != .skip else { return }
        let target = board.destination(savedPosition(board)) ?? board.own.origin
        guard board.position(target) != nil, let x = Int32(exactly: target.x),
              let y = Int32(exactly: target.y) else { return }

        func unchanged(_ origin: CGPoint) -> Bool {
            FBDesktopIsExtended(id) && CGDisplayBounds(id) == CGRect(origin: origin, size: board.own.size)
                && CGDisplayGetDisplayIDFromUUID(uuid) == id && Peer.snapshot(excluding: id) == before
        }
        // A no-op configuration is discarded by WindowServer, leaving the
        // next hotplug with no saved link description. Usually real placement
        // provides the change. Otherwise offset ONLY the new, unused virtual
        // display for this session, then commit its original origin together
        // with the known-good transport. Never touch a physical origin.
        var temporary: CGPoint?
        defer {
            if let temporary, unchanged(temporary) { _ = screen.move(to: board.own.origin) }
        }
        if action == .remember && target == board.own.origin {
            let offsets = [CGPoint(x: 0, y: 1), CGPoint(x: 0, y: -1),
                           CGPoint(x: 1, y: 0), CGPoint(x: -1, y: 0)]
            guard let point = offsets.map({ CGPoint(x: target.x + $0.x, y: target.y + $0.y) })
                .first(where: { board.position($0) != nil }), unchanged(target) else { return }
            temporary = point
            guard screen.move(to: point) else { return }
        }
        var transaction: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&transaction) == .success, let config = transaction else { return }
        let start = temporary ?? board.own.origin
        guard unchanged(start), CGConfigureDisplayOrigin(config, id, x, y) == .success else {
            CGCancelDisplayConfiguration(config)
            return
        }
        for (display, desired) in signals {
            guard let mode = before[display]?.mode, let expected = current[display],
                  FBStageOutputChoice(config, display, mode, expected.format, desired.format) else {
                CGCancelDisplayConfiguration(config)
                return
            }
        }
        guard unchanged(start), ProcessInfo.processInfo.systemUptime - attachedAt < 2.0 else {
            CGCancelDisplayConfiguration(config)
            return
        }
        guard CGCompleteDisplayConfiguration(config, .permanently) == .success, unchanged(target),
              readSignals(before) == signals else { return }
        defaults.set(signature, forKey: key)
    }

    // WindowServer can insert a new virtual display into the phone's
    // rectangle, pushing the phone right by exactly our new width. Undo
    // only that automatic displacement, once, before observing the layout.
    // A changed topology, a manual move or a different scaling cancels it.
    private func restorePhone(_ id: CGDirectDisplayID, before: [CGDirectDisplayID: Peer]) {
        let own = CGDisplayBounds(id)
        guard !own.isEmpty,
              let now = Peer.snapshot(excluding: id), now.keys == before.keys,
              let phone = before.keys.first(where: { MirrorSelection.isPhone($0) && before[$0]?.frame.origin == own.origin }),
              let original = before[phone], !original.primary else { return }
        var displaced = before
        displaced[phone]?.frame.origin.x += own.width
        guard now == displaced, let edge = before.values.max(by: { $0.frame.maxX < $1.frame.maxX })?.frame else { return }
        let destination = CGRect(origin: CGPoint(x: edge.maxX, y: edge.minY), size: own.size)
        guard !before.values.contains(where: { !$0.frame.intersection(destination).isEmpty }),
              let sinkX = Int32(exactly: destination.minX), let sinkY = Int32(exactly: destination.minY),
              let priorX = Int32(exactly: original.frame.minX), let priorY = Int32(exactly: original.frame.minY)
        else { return }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let config else { return }
        guard FBDesktopIsExtended(id), CGDisplayBounds(id) == own, MirrorSelection.isPhone(phone),
              Peer.snapshot(excluding: id) == now,
              CGConfigureDisplayOrigin(config, id, sinkX, sinkY) == .success,
              CGConfigureDisplayOrigin(config, phone, priorX, priorY) == .success else {
            CGCancelDisplayConfiguration(config)
            return
        }
        _ = CGCompleteDisplayConfiguration(config, .forSession)
    }

    func observe(_ screen: FBVirtualDesktop, force: Bool = false) {
        let id = screen.displayID
        guard FBDesktopIsExtended(id) else {
            activeKey = nil
            lastOrigin = nil
            last = nil
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        if !force, lastOrigin == CGDisplayBounds(id).origin, now - lastCheck < 1.0 { return }
        guard let board = Board(id) else { return }
        lastCheck = now
        if activeKey != board.key {
            activeKey = board.key
            last = savedPosition(board)
            restoring = true
        }
        if restoring {
            restoring = false
            if let desired = board.destination(last), desired != board.own.origin {
                if screen.move(to: desired) { lastOrigin = desired; return }
                // WindowServer may still be applying its initial display transaction.
                restoring = true
                return
            }
            // On a fresh topology keep the user's system arrangement, if valid.
            if board.position(board.own.origin) == nil { _ = screen.placeAtRight(); return }
        }
        guard let point = board.position(board.own.origin) else { return }
        lastOrigin = point.origin
        if point != last {
            defaults.set(try? JSONEncoder().encode(point), forKey: board.key)
            last = point
        }
    }
}
