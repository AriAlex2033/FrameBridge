import Foundation
import VirtualDesktop

// Synthetic identities only. No display queries, capture or hardware output.
@main struct MirrorReuseTests {
    static func main() {
        let desktop = MirrorSelection(id: 0, uuid: nil, phone: false)
        let uuid = CFUUIDCreate(nil)!
        let display = MirrorSelection(id: 12, uuid: uuid, phone: false)
        let same = MirrorSelection(id: 12, uuid: CFUUIDCreateFromUUIDBytes(nil, CFUUIDGetUUIDBytes(uuid)), phone: false)
        let recycled = MirrorSelection(id: 12, uuid: CFUUIDCreate(nil), phone: false)
        let renumbered = MirrorSelection(id: 13, uuid: uuid, phone: false)
        let changedPath = MirrorSelection(id: 12, uuid: uuid, phone: true)
        let phone = MirrorSelection(id: 14, uuid: CFUUIDCreate(nil), phone: true)

        for active in [desktop, display, phone] {
            precondition(active.canReuse(for: active, pending: nil, receivedFrame: true, valid: true))
            precondition(!active.canReuse(for: active, pending: active, receivedFrame: true, valid: true))
            precondition(!active.canReuse(for: active, pending: recycled, receivedFrame: true, valid: true))
            precondition(!active.canReuse(for: active, pending: nil, receivedFrame: false, valid: true))
            precondition(!active.canReuse(for: active, pending: nil, receivedFrame: true, valid: false))
        }
        precondition(display.canReuse(for: same, pending: nil, receivedFrame: true, valid: true))
        precondition(!display.canReuse(for: recycled, pending: nil, receivedFrame: true, valid: true))
        precondition(!display.canReuse(for: renumbered, pending: nil, receivedFrame: true, valid: true))
        precondition(!display.canReuse(for: changedPath, pending: nil, receivedFrame: true, valid: true))
        precondition(desktop.needsDesktop && !phone.needsDesktop && !display.needsDesktop)
        precondition(!phone.canReuse(for: desktop, pending: nil, receivedFrame: true, valid: true))
        precondition(!desktop.canReuse(for: phone, pending: nil, receivedFrame: true, valid: true))
        print("PASS capture reuse, pending changes, invalid streams, UUID and phone routing")
        externalFormats()
    }

    static func externalFormats() {
        let rgb = ExternalSignal(format: FBOutputFormat(bitDepth: 8, range: 1, transfer: 0, encoding: 0), isDefault: false)
        let yuv = ExternalSignal(format: FBOutputFormat(bitDepth: 8, range: 0, transfer: 0, encoding: 1), isDefault: true)
        let tenBit = ExternalSignal(format: FBOutputFormat(bitDepth: 10, range: 0, transfer: 0, encoding: 3), isDefault: false)
        let hdr = ExternalSignal(format: FBOutputFormat(bitDepth: 10, range: 0, transfer: 2, encoding: 3), isDefault: false)
        let two: [CGDirectDisplayID: ExternalSignal] = [16: rgb, 72: tenBit]
        precondition(ExternalSignal.action(before: [:], now: [:], remembered: false) == .skip)
        precondition(ExternalSignal.action(before: [16: yuv], now: [16: yuv], remembered: false) == .skip)
        precondition(ExternalSignal.action(before: two, now: two, remembered: false) == .remember)
        precondition(ExternalSignal.action(before: two, now: two, remembered: true) == .skip)
        precondition(ExternalSignal.action(before: two, now: [16: yuv, 72: tenBit], remembered: true) == .restore)
        precondition(ExternalSignal.action(before: [72: yuv], now: [72: rgb], remembered: true) == .restore)
        precondition(ExternalSignal.action(before: two, now: [16: rgb, 72: hdr], remembered: false) == .skip)
        precondition(ExternalSignal.action(before: two, now: [16: rgb], remembered: false) == .skip)
        precondition(ExternalSignal.action(before: two, now: [16: rgb, 81: tenBit], remembered: false) == .skip)
        let uuid = CFUUIDCreate(nil)!
        func peer(_ uid: CFUUID, _ hz: Double = 60, _ x: Int = 0, _ width: Int = 3840) -> Arrangement.Peer {
            Arrangement.Peer(uuid: uid, primary: false, mode: 50, raster: CGSize(width: width, height: 2160),
                             refresh: hz, frame: CGRect(x: x, y: 0, width: 2560, height: 1440))
        }
        precondition(peer(uuid) != peer(CFUUIDCreate(nil)!))
        precondition(peer(uuid) != peer(uuid, 59.94))
        precondition(peer(uuid) != peer(uuid, 60, 1))
        precondition(peer(uuid) != peer(uuid, 60, 0, 4096))
        print("PASS independent signal formats, saved groups, topology, HDR, raster and refresh guards")
    }
}
