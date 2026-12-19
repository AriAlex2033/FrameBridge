import Foundation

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
    }
}
