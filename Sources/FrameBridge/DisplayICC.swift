import CoreGraphics
import Foundation
import simd

enum RGBSpace: String, CaseIterable, Codable {
    case rec709 = "Rec.709", dciP3 = "DCI-P3", bt2020 = "BT.2020", displayP3 = "Display P3"
    case p3D65 = "P3-D65", p3D60 = "P3-D60", p3D50 = "P3-D50", sRGB = "sRGB"

    var defaultGamma: Transfer {
        switch self {
        case .rec709, .bt2020: return .g24
        case .displayP3, .sRGB: return .sRGB
        case .dciP3, .p3D65, .p3D60, .p3D50: return .g26
        }
    }
    var defaultWhite: WhitePoint {
        switch self {
        case .dciP3: return .dci
        case .p3D60: return .d60
        case .p3D50: return .d50
        default: return .d65
        }
    }
    fileprivate var primaries: simd_double3x3 {
        switch self {
        case .rec709, .sRGB: return .init(xyz(0.64, 0.33), xyz(0.30, 0.60), xyz(0.15, 0.06))
        case .bt2020: return .init(xyz(0.708, 0.292), xyz(0.170, 0.797), xyz(0.131, 0.046))
        default: return .init(xyz(0.68, 0.32), xyz(0.265, 0.69), xyz(0.15, 0.06))
        }
    }
}

private func xyz(_ x: Double, _ y: Double) -> SIMD3<Double> { .init(x/y, 1, (1-x-y)/y) }

enum WhitePoint: String, CaseIterable, Codable {
    case d65 = "D65", d60 = "D60", d50 = "D50", dci = "DCI", aces = "ACES"
    var xy: (Double, Double) {
        switch self {
        case .d65: return (0.3127, 0.3290)
        case .d60: return (0.32163, 0.33774)
        case .d50: return (0.34567, 0.35850)
        case .dci: return (0.314, 0.351)
        case .aces: return (0.32168, 0.33767)
        }
    }
}

enum Transfer: String, CaseIterable, Codable {
    case g196 = "1.96", g20 = "2.0", g21 = "2.1", g22 = "2.2", g23 = "2.3"
    case g24 = "2.4", g25 = "2.5", g26 = "2.6"
    case sRGB = "sRGB", rec709 = "BT.709", bt2020 = "BT.2020"

    var label: String { Double(rawValue) == nil ? "\(rawValue) 分段" : rawValue }
    fileprivate var curve: [Double] {
        // ICC parametric curves map encoded display RGB to relative linear light.
        // Type 3: (aX+b)^g for X >= d, cX otherwise. Type 0: X^g.
        switch self {
        case .sRGB: return [2.4, 1/1.055, 0.055/1.055, 1/12.92, 0.04045]
        // ColorSync treats the type 3 BT.709 signature as display gamma 2.4.
        // Use the equivalent type 4 with zero offsets for the explicit inverse OETF.
        case .rec709: return [1/0.45, 1/1.099, 0.099/1.099, 1/4.5, 0.081, 0, 0]
        case .bt2020: return [1/0.45, 1/1.0993, 0.0993/1.0993, 1/4.5, 0.08145]
        default: return [Double(rawValue)!]
        }
    }
}

struct ProfileSpec: Codable, Equatable {
    var space: RGBSpace
    var gamma: Transfer
    var white: WhitePoint
    init(_ space: RGBSpace = .rec709, gamma: Transfer? = nil, white: WhitePoint? = nil) {
        self.space = space
        self.gamma = gamma ?? space.defaultGamma
        self.white = white ?? space.defaultWhite
    }
    var name: String {
        let primaries: String
        switch space {
        case .p3D50, .p3D60, .p3D65: primaries = "P3"
        default: primaries = space.rawValue
        }
        let curve = Double(gamma.rawValue) == nil ? "\(gamma.rawValue) TRC" : "Gamma \(gamma.rawValue)"
        return "FrameBridge · \(primaries) · \(curve) · \(white.rawValue)"
    }
    var filename: String { "FB4_\(space.rawValue)_\(gamma.rawValue)_\(white.rawValue).icc" }
    init?(filename: String) {
        let parts = URL(fileURLWithPath: filename).deletingPathExtension().lastPathComponent.components(separatedBy: "_")
        guard parts.count == 4, parts[0] == "FB4", let space = RGBSpace(rawValue: parts[1]),
              let gamma = Transfer(rawValue: parts[2]), let white = WhitePoint(rawValue: parts[3]) else { return nil }
        self.init(space, gamma: gamma, white: white)
    }

    // ICC v4 RGB matrix + per-channel parametric TRCs. Adapt from the chosen
    // display white to the D50 PCS, recording the actual adaptation in chad.
    func icc() -> Data {
        let pcs = SIMD3<Double>(0.9642, 1, 0.8249)
        let wp = xyz(white.xy.0, white.xy.1)
        let m = simd_double3x3(rows: [
            SIMD3(0.8951, 0.2664, -0.1614),
            SIMD3(-0.7502, 1.7135, 0.0367),
            SIMD3(0.0389, -0.0685, 1.0296)
        ])
        let adapt = m.inverse * simd_double3x3(diagonal: (m * pcs) / (m * wp)) * m
        let p = space.primaries
        let rgb = adapt * (p * simd_double3x3(diagonal: p.inverse * wp))
        func u16(_ n: UInt16) -> Data { withUnsafeBytes(of: n.bigEndian) { Data($0) } }
        func u32(_ n: Int) -> Data { withUnsafeBytes(of: UInt32(truncatingIfNeeded: n).bigEndian) { Data($0) } }
        func fixed(_ n: Double) -> Data { u32(Int((n * 65536).rounded())) }
        func vector(_ v: SIMD3<Double>) -> Data { fixed(v.x) + fixed(v.y) + fixed(v.z) }
        func type(_ name: String) -> Data { Data(name.utf8) + u32(0) }
        func mluc(_ s: String) -> Data {
            let bytes = s.data(using: .utf16BigEndian)!
            return type("mluc") + u32(1) + u32(12) + Data("enUS".utf8) + u32(bytes.count) + u32(28) + bytes
        }
        let parameters = gamma.curve
        var trc = type("para") + u16(parameters.count == 1 ? 0 : (parameters.count == 7 ? 4 : 3)) + u16(0)
        for v in parameters { trc += fixed(v) }
        var chad = type("sf32")
        for i in 0..<3 { chad += vector(adapt.transpose[i]) }
        let tags = [
            ("desc", mluc(name)), ("cprt", mluc("FrameBridge")), ("wtpt", type("XYZ ") + vector(pcs)),
            ("chad", chad), ("rXYZ", type("XYZ ") + vector(rgb[0])), ("gXYZ", type("XYZ ") + vector(rgb[1])),
            ("bXYZ", type("XYZ ") + vector(rgb[2])), ("rTRC", trc), ("gTRC", trc), ("bTRC", trc)
        ]
        var header = u32(0) + u32(0) + u32(0x04300000) + Data("mntrRGB XYZ ".utf8)
        for part: UInt16 in [2026, 1, 1, 0, 0, 0] { header += u16(part) }
        header += Data("acspAPPL".utf8) + Data(count: 24) + vector(pcs) + Data("FrBg".utf8) + Data(count: 44)
        precondition(header.count == 128)
        var index = u32(tags.count)
        var body = Data()
        for (tag, data) in tags {
            index += Data(tag.utf8) + u32(132 + tags.count * 12 + body.count) + u32(data.count)
            body += data
            while !body.count.isMultiple(of: 4) { body.append(0) }
        }
        header.replaceSubrange(0..<4, with: u32(header.count + index.count + body.count))
        return header + index + body
    }
}
