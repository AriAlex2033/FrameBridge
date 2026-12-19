import AppKit
import ColorSync
import CoreImage
import CoreVideo
import VirtualDesktop

struct MirrorTarget: Identifiable, Equatable {
    let id: CGDirectDisplayID
    let name: String
    private let uuid: CFUUID

    var available: Bool {
        guard let selection = MirrorSelection(id) else { return false }
        return selection.uuid == uuid
    }

    @MainActor static var screens: [MirrorTarget] {
        NSScreen.screens.compactMap { screen in
            guard let id = screen.deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID,
                  let selection = MirrorSelection(id), let uuid = selection.uuid else { return nil }
            return MirrorTarget(id: id, name: screen.localizedName, uuid: uuid)
        }
    }
}

/// A display number may be reused by WindowServer. Bind explicit choices
/// to the source UUID before opening/reconfiguring our virtual display.
struct MirrorSelection: Equatable {
    let id: CGDirectDisplayID
    let uuid: CFUUID?
    let phone: Bool

    // Explicit mirrors capture existing displays without a Quartz mirror set.
    // Only an independent desktop needs a new virtual display.
    var needsDesktop: Bool { id == 0 }
    func canReuse(for request: Self, pending: Self?, receivedFrame: Bool, valid: Bool) -> Bool {
        pending == nil && receivedFrame && valid && self == request
    }
}

extension MirrorSelection {
    static func isPhone(_ id: CGDirectDisplayID) -> Bool {
        id != 0 && CGDisplayVendorNumber(id) == 0x4d44 && CGDisplayModelNumber(id) == 1
    }

    init?(_ id: CGDirectDisplayID) {
        self.id = id
        phone = Self.isPhone(id)
        uuid = id == 0 ? nil : CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue()
        guard available else { return nil }
    }

    var available: Bool {
        if id == 0 { return true }
        guard let uuid, CGDisplayIsOnline(id) != 0, CGDisplayIsActive(id) != 0,
              CGDisplayMirrorsDisplay(id) == 0, !FBDesktopIsOwned(id),
              Self.isPhone(id) == phone, CGDisplayGetDisplayIDFromUUID(uuid) == id else { return false }
        // The phone application's safety checks require its screen to remain
        // independent. Do not enroll the phone in a native mirror group.
        return !phone || (CGDisplayIsInMirrorSet(id) == 0 && CGDisplayIsInHWMirrorSet(id) == 0)
    }
}

// ScreenCaptureKit exposes the primary of a Quartz mirror set, not its
// inactive followers. Capture a phone only by explicit, UUID-bound choice,
// never by inheriting a pairing restored by the system.
struct CaptureRoute: Equatable {
    let sink: CGDirectDisplayID
    let input: CGDirectDisplayID
    let size: CGSize
    let sourceSpace: CGColorSpace
    let outputSpace: CGColorSpace
    let selected: MirrorSelection
    var mirrored: Bool { input != sink }

    // Zero sink is reserved for an explicit mirror. Never pass zero to
    // a display API since it could designate the default screen.
    init?(mirroring selection: MirrorSelection, to space: CGColorSpace) {
        guard !selection.needsDesktop, selection.available else { return nil }
        let bounds = CGDisplayBounds(selection.id)
        guard !bounds.isEmpty, !bounds.isInfinite else { return nil }
        sink = 0
        selected = selection
        input = selection.id
        size = bounds.size
        sourceSpace = CGDisplayCopyColorSpace(input)
        outputSpace = space
    }

    init?(_ sink: CGDirectDisplayID) {
        let native = FBDesktopSourceID(sink)
        guard native != 0, !MirrorSelection.isPhone(native),
              let selection = MirrorSelection(native == sink ? 0 : native) else { return nil }
        selected = selection
        let input = selected.id == 0 ? sink : selected.id
        let size = CGDisplayBounds(input).size
        guard size.width > 0 && size.height > 0 else { return nil }
        self.sink = sink
        self.input = input
        self.size = size
        self.sourceSpace = CGDisplayCopyColorSpace(input)
        self.outputSpace = CGDisplayCopyColorSpace(sink)
    }

    var current: Bool {
        guard selected.available, CGDisplayBounds(input).size == size else { return false }
        if sink != 0 {
            guard FBDesktopSourceID(sink) == input,
                  CFEqual(outputSpace, CGDisplayCopyColorSpace(sink)) else { return false }
        }
        return !mirrored || CFEqual(sourceSpace, CGDisplayCopyColorSpace(input))
    }

    // Fit into an even-pixel rectangle for the downstream 4:2:2 signal.
    var destination: CGRect {
        let scale = min(1920 / size.width, 1080 / size.height)
        let w = min(1920, max(4, (size.width * scale / 4).rounded() * 4))
        let h = min(1080, max(4, (size.height * scale / 4).rounded() * 4))
        return CGRect(x: (1920-w)/2, y: (1080-h)/2, width: w, height: h)
    }
}

// The compositor already encodes an extended desktop in its display ICC.
// For a mirror, convert once from the source ICC to the selected output ICC.
// Reuse a bounded pool. A late consumer may delay one frame, never the queue.
final class MirrorFrames {
    private let context = CIContext(options: [.cacheIntermediates: false, .name: "FrameBridge Mirror"])
    private let pool: CVPixelBufferPool
    private let route: CaptureRoute
    private let limits = [kCVPixelBufferPoolAllocationThresholdKey as String: 5] as CFDictionary

    init(route: CaptureRoute) throws {
        self.route = route
        let attrs: [String: Any] = [
            kCVPixelBufferWidthKey as String: 1920,
            kCVPixelBufferHeightKey as String: 1080,
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:],
            kCVPixelBufferMetalCompatibilityKey as String: true
        ]
        var result: CVPixelBufferPool?
        guard CVPixelBufferPoolCreate(nil, nil, attrs as CFDictionary, &result) == kCVReturnSuccess,
              let result else { throw ColorFailure("无法分配镜像输出缓冲区。") }
        pool = result
    }

    func converted(_ image: CVPixelBuffer) -> CVPixelBuffer? {
        var frame: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(nil, pool, limits, &frame) == kCVReturnSuccess,
              let frame else { return nil }
        let attachment = CVBufferCopyAttachment(image, kCVImageBufferCGColorSpaceKey, nil)
        let source: CGColorSpace
        if let attachment, CFGetTypeID(attachment) == CGColorSpace.typeID {
            source = attachment as! CGColorSpace
        } else { source = route.sourceSpace }
        let input = CIImage(cvPixelBuffer: image, options: [.colorSpace: source])
        context.render(input, to: frame, bounds: input.extent, colorSpace: route.outputSpace)
        CVBufferSetAttachment(frame, kCVImageBufferCGColorSpaceKey, route.outputSpace, .shouldPropagate)
        return frame
    }
}
