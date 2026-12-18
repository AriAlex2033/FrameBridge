import ColorSync
import CoreGraphics
import Foundation
import VirtualDesktop

/// Keep a separate position for each set of connected displays. The indices
/// assigned by WindowServer change across launches. Persist UUIDs and edges.
@MainActor final class Arrangement {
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
    }

    private let defaults: UserDefaults
    private var activeKey: String?
    private var last: Position?
    private var lastOrigin: CGPoint?
    private var lastCheck: TimeInterval = 0
    private var restoring = false
    private var beforeAttach: [CGDirectDisplayID: Peer]?
    private var attachedAt: TimeInterval = 0

    init(defaults: UserDefaults) { self.defaults = defaults }

    private struct Peer: Equatable {
        let uuid: CFUUID
        let primary: Bool
        let mode: Int32?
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
                let mode = MirrorSelection.isPhone(id) ? nil : CGDisplayCopyDisplayMode(id)?.ioDisplayModeID
                guard mode != nil || MirrorSelection.isPhone(id) else { return nil }
                result[id] = Peer(uuid: uuid, primary: CGDisplayIsMain(id) != 0,
                                  mode: mode, frame: rect)
            }
            return result
        }
    }

    func willAttach() {
        attachedAt = ProcessInfo.processInfo.systemUptime
        beforeAttach = Peer.snapshot()
    }

    // WindowServer can insert a new virtual display into the phone's
    // rectangle, pushing the phone right by exactly our new width. Undo
    // only that automatic displacement, once, before observing the layout.
    // A changed topology, a manual move or a different scaling cancels it.
    func didAttach(_ screen: FBVirtualDesktop) {
        defer { beforeAttach = nil }
        let id = screen.displayID
        let own = CGDisplayBounds(id)
        guard let before = beforeAttach, FBDesktopIsExtended(id), !own.isEmpty,
              ProcessInfo.processInfo.systemUptime - attachedAt < 2.0,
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
            last = defaults.data(forKey: board.key).flatMap { try? JSONDecoder().decode(Position.self, from: $0) }
            restoring = true
        }
        if restoring {
            restoring = false
            if let saved = last, let anchor = board.others.first(where: { $0.id == saved.anchor }) {
                let relative = saved.placed(nextTo: anchor.rect, size: board.own.size)
                let desired = [relative, saved.origin].first { board.position($0) != nil }
                if let desired, desired != board.own.origin {
                    if screen.move(to: desired) { lastOrigin = desired; return }
                    // WindowServer may still be applying its initial display transaction.
                    restoring = true
                    return
                }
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
