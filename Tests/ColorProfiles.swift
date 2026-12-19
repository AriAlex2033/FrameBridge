// In-memory regression checks. No display, installation, GUI, or DeckLink required.
// xcrun swiftc -swift-version 5 Sources/FrameBridge/DisplayICC.swift Tests/ColorProfiles.swift -o .build/field/ColorProfiles
import Foundation
import ColorSync
import CoreGraphics
import simd

private typealias V = SIMD3<Double>
private typealias Matrix = simd_double3x3
private let d50 = V(0.9642, 1, 0.8249)  // ICC PCS illuminant, not the physical D50 preset
private let unit = 1.0 / 65536         // s15Fixed16
private let gray = [0.0, 0.001, 0.018, 0.04, 0.041, 0.0809, 0.0811, 0.0814, 0.0815,
                    0.125, 0.18, 0.25, 0.5, 0.75, 0.92, 1]
private let probes = gray.map { V(repeating: $0) } + [
    V(1,0,0), V(0,1,0), V(0,0,1), V(0.1,0.55,0.75), V(0.82,0.02,0.24)
]

private struct Failure: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}

private func check(_ ok: Bool, _ message: @autoclosure () -> String) throws {
    if !ok { throw Failure(message()) }
}

private func near(_ got: V, _ expected: V, _ tolerance: Double, _ why: String) throws {
    try check((0..<3).allSatisfy { abs(got[$0] - expected[$0]) <= tolerance },
              "\(why): got \(got), expected \(expected) ±\(tolerance)")
}

// Independent reference values; do not derive these from the production xy or curve.
private func referenceWhite(_ w: WhitePoint) -> V {
    let x, y: Double
    switch w {
    case .d65: (x,y) = (0.3127, 0.3290)
    case .d60: (x,y) = (0.32163, 0.33774)
    case .d50: (x,y) = (0.34567, 0.35850)
    case .dci: (x,y) = (0.314, 0.351)
    case .aces: (x,y) = (0.32168, 0.33767)
    }
    return V(x,y,1-x-y) / y
}

private func referenceLinear(_ x: Double, _ gamma: Transfer) -> Double {
    switch gamma {
    case .sRGB: return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
    case .rec709: return x < 0.081 ? x / 4.5 : pow((x + 0.099) / 1.099, 1/0.45)
    case .bt2020: return x < 0.08145 ? x / 4.5 : pow((x + 0.0993) / 1.0993, 1/0.45)
    default: return pow(x, Double(gamma.rawValue)!)
    }
}

// Read the actual serialized profile, including negative PCS matrix entries.
private extension Data {
    func u16(_ i: Int) -> Int { Int(self[i]) << 8 | Int(self[i+1]) }
    func u32(_ i: Int) -> Int { u16(i) << 16 | u16(i+2) }
    func fixed(_ i: Int) -> Double { Double(Int32(truncatingIfNeeded: u32(i))) * unit }
    func vector(_ i: Int) -> V { V(fixed(i), fixed(i+4), fixed(i+8)) }
    func sig(_ i: Int) -> String { String(decoding: self[i..<(i+4)], as: UTF8.self) }

    func tags() throws -> [String:Data] {
        try check(count >= 132 && u32(0) == count && count % 4 == 0, "invalid profile length")
        try check(self[8] == 4 && sig(12) == "mntr" && sig(16) == "RGB " &&
                  sig(20) == "XYZ " && sig(36) == "acsp", "invalid ICC v4 RGB monitor header")
        try near(vector(68), d50, 0.51 * unit, "header illuminant")
        let n = u32(128), start = 132 + 12*n
        try check(start <= count, "truncated tag directory")
        var tags = [String:Data](), ranges = [Range<Int>]()
        for i in stride(from: 132, to: start, by: 12) {
            let key = sig(i), offset = u32(i+4), size = u32(i+8)
            let range = offset..<(offset + size)
            try check(tags[key] == nil && offset >= start && offset % 4 == 0 && size >= 8 &&
                      offset + size <= count && u32(offset+4) == 0, "invalid tag \(key)")
            try check(ranges.allSatisfy { $0 == range || !$0.overlaps(range) }, "overlapping tag \(key)")
            ranges.append(range)
            tags[key] = subdata(in: range)
        }
        for key in ["desc","cprt","wtpt","chad","rXYZ","gXYZ","bXYZ","rTRC","gTRC","bTRC"] {
            try check(tags[key] != nil, "missing tag \(key)")
        }
        return tags
    }

    func localizedText() throws -> String {
        try check(count >= 28 && sig(0) == "mluc" && u32(8) >= 1 && u32(12) == 12, "invalid mluc")
        let size = u32(20), offset = u32(24)
        try check(offset >= 28 && size % 2 == 0 && offset + size <= count, "invalid text range")
        guard let s = String(data: self[offset..<(offset+size)], encoding: .utf16BigEndian), !s.isEmpty
        else { throw Failure("invalid UTF-16 text") }
        return s
    }

    func checkTRC(_ gamma: Transfer) throws {
        try check(count >= 16 && sig(0) == "para" && u16(10) == 0, "invalid parametric TRC")
        let kind = u16(8), g = fixed(12)
        let sizes = [0:16, 3:32, 4:40]
        try check(sizes[kind] == count && g > 0, "invalid TRC type or length")
        for x in gray {
            let y: Double
            if kind == 0 { y = pow(x,g) }
            else if x >= fixed(28) {
                y = pow(fixed(16)*x + fixed(20),g) + (kind == 4 ? fixed(32) : 0)
            } else {
                y = fixed(24)*x + (kind == 4 ? fixed(36) : 0)
            }
            try check(abs(y - referenceLinear(x,gamma)) < 2*unit, "TRC mismatch at \(x): \(y)")
        }
    }
}

private func readMatrix(_ data: Data, _ spec: ProfileSpec) throws -> Matrix {
    let tags = try data.tags()
    let desc = try tags["desc"]!.localizedText()
    try check(desc == spec.name, "wrong profile description")
    _ = try tags["cprt"]!.localizedText()
    for key in ["rTRC","gTRC","bTRC"] { try tags[key]!.checkTRC(spec.gamma) }
    func xyz(_ key: String) throws -> V {
        let tag = tags[key]!
        try check(tag.count == 20 && tag.sig(0) == "XYZ ", "invalid XYZ tag \(key)")
        return tag.vector(8)
    }
    try near(xyz("wtpt"), d50, 0.51*unit, "media white")
    let rgb = try Matrix(xyz("rXYZ"),xyz("gXYZ"),xyz("bXYZ"))
    let tag = tags["chad"]!
    try check(tag.count == 44 && tag.sig(0) == "sf32", "invalid chad")
    let chad = Matrix(rows: [tag.vector(8),tag.vector(20),tag.vector(32)])
    let white = referenceWhite(spec.white)
    try near(chad * white, d50, 2*unit, "adapted physical white")
    try near(rgb * V(repeating: 1), d50, 2*unit, "sum of PCS colorants")
    // A Bradford adaptation must scale each cone response independently.
    for axis in [V(0.8951,0.2664,-0.1614), V(-0.7502,1.7135,0.0367), V(0.0389,-0.0685,1.0296)] {
        try near(chad.transpose * axis, axis * (dot(axis,d50) / dot(axis,white)), 2*unit, "chad row")
    }
    let physical = chad.inverse * rgb
    try near(physical * V(repeating: 1), white, 4*unit, "native white")
    let primaries: [V]
    switch spec.space {
    case .rec709, .sRGB: primaries = [V(0.64,0.33,0.03), V(0.30,0.60,0.10), V(0.15,0.06,0.79)]
    case .bt2020: primaries = [V(0.708,0.292,0), V(0.170,0.797,0.033), V(0.131,0.046,0.823)]
    default: primaries = [V(0.68,0.32,0), V(0.265,0.69,0.045), V(0.15,0.06,0.79)]
    }
    for i in 0..<3 {
        let v = physical[i]
        try check(v.y > 0, "non-positive primary luminance")
        try near(v / (v.x+v.y+v.z), primaries[i], 4*unit, "native primary \(i)")
    }
    if spec == ProfileSpec() {
        try near(physical.transpose[1], V(0.21263901,0.71516868,0.07219232), 2*unit, "Rec.709 luma")
    }
    return rgb
}

// Verify the system actually applies the TRC. A structurally valid profile may
// still trigger a platform-specific substitute curve in ColorSync.
private func convertToXYZ(_ data: Data) throws -> [Float] {
    guard let cg = CGColorSpace(iccData:data as CFData), cg.model == .rgb, cg.numberOfComponents == 3,
          let input = ColorSyncProfileCreate(data as CFData,nil)?.takeRetainedValue(),
          let output = ColorSyncProfileCreateWithName(kColorSyncGenericXYZProfile.takeUnretainedValue())?.takeRetainedValue()
    else { throw Failure("CoreGraphics or ColorSync rejected profile") }
    var error: Unmanaged<CFError>?, warning: Unmanaged<CFError>?
    let verified = ColorSyncProfileVerify(input,&error,&warning)
    let err = error?.takeRetainedValue(), warn = warning?.takeRetainedValue()
    try check(verified && err == nil && warn == nil, "ColorSync verification: \(String(describing: err ?? warn))")
    func stage(_ p: ColorSyncProfile, _ tag: Unmanaged<CFString>) -> [String:Any] {
        [kColorSyncProfile.takeUnretainedValue() as String: p,
         kColorSyncRenderingIntent.takeUnretainedValue() as String: kColorSyncRenderingIntentRelative.takeUnretainedValue(),
         kColorSyncTransformTag.takeUnretainedValue() as String: tag.takeUnretainedValue()]
    }
    let stages = [stage(input,kColorSyncTransformDeviceToPCS),stage(output,kColorSyncTransformPCSToDevice)]
    let options = [kColorSyncConvertQuality.takeUnretainedValue() as String:kColorSyncBestQuality.takeUnretainedValue()]
    guard let t = ColorSyncTransformCreate(stages as CFArray,options as CFDictionary)?.takeRetainedValue()
    else { throw Failure("cannot create RGB to XYZ transform") }
    var samples = probes.flatMap { [Float($0.x),Float($0.y),Float($0.z)] }
    var result = [Float](repeating: .nan, count: samples.count)
    let row = samples.count * MemoryLayout<Float>.stride
    try check(ColorSyncTransformConvert(t,probes.count,1,&result,kColorSync32BitFloat,0,row,
                                        &samples,kColorSync32BitFloat,0,row,nil), "transform failed")
    return result
}

// Independent control. CoreGraphics writes its own calibrated RGB profile,
// using the same D50 colorants but no FrameBridge ICC tag or curve code.
private func calibratedControl(_ rgb: Matrix, _ gamma: Double) throws -> [Float] {
    let white = [d50.x, d50.y, d50.z].map { CGFloat($0) }
    let matrix = (0..<3).flatMap { col in (0..<3).map { row in CGFloat(rgb[col][row]) } }
    let powers = [CGFloat](repeating: CGFloat(gamma), count: 3)
    guard let space = CGColorSpace(calibratedRGBWhitePoint: white, blackPoint: nil,
                                   gamma: powers, matrix: matrix),
          let bytes = space.copyICCData() as Data? else { throw Failure("cannot create calibrated control") }
    return try convertToXYZ(bytes)
}

private func checkTransform(_ data: Data, _ spec: ProfileSpec, _ rgb: Matrix) throws -> Double {
    let result = try convertToXYZ(data)
    // macOS 26 ColorSync can linearize the toe of a pure power function.
    // Compare to Apple's own equivalent ICC conversion in that case, while
    // readMatrix / checkTRC always validate the exact serialized transfer.
    let os26 = ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 26
    let power = Double(spec.gamma.rawValue)
    let control = try power.map { try calibratedControl(rgb, $0) }
    for (i,p) in probes.enumerated() {
        let c = V(Double(result[3*i]),Double(result[3*i+1]),Double(result[3*i+2]))
        let l = V(referenceLinear(p.x,spec.gamma),referenceLinear(p.y,spec.gamma),referenceLinear(p.z,spec.gamma))
        if let control {
            let apple = V(Double(control[3*i]), Double(control[3*i+1]), Double(control[3*i+2]))
            // CoreGraphics can round negative colorants one fixed-point unit
            // toward zero. Compare every probe, including saturated primaries.
            try near(c, apple, 2*unit, "ColorSync vs calibrated RGB at \(p)")
        }
        let expected = rgb * l
        if os26, control != nil, (0..<3).contains(where: { p[$0] > 0 && p[$0] < 0.18 }) {
            // Only the shadows use the independent platform reference. For
            // mixed samples retain the power check on every brighter channel.
            let linear = rgb.inverse * c
            for k in 0..<3 where p[k] >= 0.18 {
                try check(abs(linear[k] - l[k]) <= 4*unit, "ColorSync channel \(k) at \(p)")
            }
            if spec == ProfileSpec(), abs(c.y - expected.y) > 4*unit {
                print("ColorSync shadow response", p, c, "power curve", expected)
            }
        } else {
            try near(c, expected, 4*unit, "ColorSync XYZ at \(p)")
        }
    }
    return Double(result[3 * gray.firstIndex(of: 0.5)! + 1])
}

@main struct ColorProfiles {
    static func main() {
        let defaults: [(RGBSpace,Transfer,WhitePoint)] = [
            (.rec709,.g24,.d65), (.bt2020,.g24,.d65), (.dciP3,.g26,.dci), (.displayP3,.sRGB,.d65),
            (.p3D50,.g26,.d50), (.p3D60,.g26,.d60), (.p3D65,.g26,.d65), (.sRGB,.sRGB,.d65)
        ]
        var files = Set<String>(), passed = 0, failures = 0
        do {
            try check(ProfileSpec() == ProfileSpec(.rec709,gamma:.g24,white:.d65), "wrong default")
            try check(defaults.count == RGBSpace.allCases.count && Transfer.allCases.count == 11 &&
                      WhitePoint.allCases.count == 5, "preset inventory changed")
            for (space,gamma,white) in defaults {
                try check(ProfileSpec(space) == ProfileSpec(space,gamma:gamma,white:white), "wrong \(space) defaults")
            }
        } catch { print("FAIL",error); exit(1) }
        for space in RGBSpace.allCases {
            for gamma in Transfer.allCases {
                for white in WhitePoint.allCases {
                    let spec = ProfileSpec(space,gamma:gamma,white:white)
                    do {
                        try check(files.insert(spec.filename).inserted && ProfileSpec(filename:spec.filename) == spec,
                                  "ambiguous filename")
                        let bytes = spec.icc()
                        let matrix = try readMatrix(bytes,spec)
                        let y = try checkTransform(bytes,spec,matrix)
                        if space == .rec709 && white == .d65 { print("Rec.709 D65 \(gamma.rawValue) 50% gray Y=\(y)") }
                        passed += 1
                    } catch {
                        failures += 1
                        if failures <= 8 { print("FAIL",spec.filename,error) }
                    }
                }
            }
        }
        print("ICC: \(passed) passed, \(failures) failed, \(passed*probes.count) verified RGB-to-XYZ samples")
        if failures != 0 { exit(1) }
    }
}
