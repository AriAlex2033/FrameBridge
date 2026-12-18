// Regenerate with: DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swift Design/RenderIcon.swift
import AppKit
import CoreGraphics
import Foundation

private let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
private let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()

private func ink(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat(hex >> 16 & 255) / 255,
        green: CGFloat(hex >> 8 & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

private func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { .init(x: x, y: y) }
private func colorRamp(_ stops: [(CGFloat, CGColor)]) -> CGGradient {
    CGGradient(
        colorsSpace: rgb, colors: stops.map { $0.1 } as CFArray,
        locations: stops.map { $0.0 })!
}

// Continuous corners, with room around the tile for the standard Mac icon shadow.
private func tile(inset: CGFloat = 0) -> CGPath {
    let path = CGMutablePath()
    let scale = 1 - inset / 412
    let transform = CGAffineTransform(translationX: 512, y: 512).scaledBy(x: scale, y: scale)
    path.move(to: point(0, -412), transform: transform)
    for index in 0..<4 {
        let t = transform.rotated(by: .pi * CGFloat(index) / 2)
        path.addCurve(
            to: point(272, -390), control1: point(149, -412),
            control2: point(220, -412), transform: t)
        path.addCurve(
            to: point(390, -272), control1: point(325, -369),
            control2: point(369, -325), transform: t)
        path.addCurve(
            to: point(412, 0), control1: point(412, -220),
            control2: point(412, -149), transform: t)
    }
    path.closeSubpath()
    return path
}

extension CGContext {
    fileprivate func clipped(to path: CGPath, draw: () -> Void) {
        saveGState()
        addPath(path)
        clip(using: .evenOdd)
        draw()
        restoreGState()
    }

    fileprivate func gradient(from start: CGPoint, to end: CGPoint, _ stops: [(CGFloat, CGColor)]) {
        drawLinearGradient(
            colorRamp(stops), start: start, end: end,
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    fileprivate func light(_ center: CGPoint, _ radius: CGFloat, _ color: Int, _ power: CGFloat) {
        let ramp = colorRamp([
            (0, ink(color, power)), (0.52, ink(color, power * 0.45)),
            (1, ink(color, 0)),
        ])
        drawRadialGradient(
            ramp, startCenter: center, startRadius: 0, endCenter: center,
            endRadius: radius, options: [])
    }

    fileprivate func outline(_ path: CGPath, width: CGFloat, color: CGColor) {
        addPath(path)
        setStrokeColor(color)
        setLineWidth(width)
        strokePath()
    }
}

private func drawIcon(_ c: CGContext, pixels: Int, scale: CGFloat) {
    func shadow(_ path: CGPath, drop: CGFloat, blur: CGFloat, color: CGColor) {
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -drop * scale), blur: blur * scale, color: color)
        c.setFillColor(ink(0x034167))
        c.addPath(path)
        c.fillPath()
        c.restoreGState()
    }

    let silhouette = tile()
    shadow(silhouette, drop: 13, blur: 25, color: ink(0x00102A, 0.32))
    shadow(silhouette, drop: 3, blur: 8, color: ink(0x00183B, 0.28))
    c.clipped(to: silhouette) {
        c.gradient(
            from: point(245, 93), to: point(767, 926),
            [
                (0, ink(0x0CDBC7)), (0.34, ink(0x00A9D0)), (0.68, ink(0x0870CE)), (1, ink(0x2934B4)),
            ])
        c.light(point(231, 144), 420, 0x65FFE7, 0.89)
        c.light(point(729, 406), 442, 0x0532AD, 0.48)
        c.light(point(126, 781), 400, 0x00E4FC, 0.58)
        c.light(point(844, 890), 290, 0x6C68FF, 0.73)

        let caustic = CGMutablePath()
        caustic.move(to: point(0, 854))
        caustic.addCurve(to: point(1024, 134), control1: point(440, 480), control2: point(720, 820))
        caustic.addLine(to: point(1024, 1024))
        caustic.addLine(to: point(0, 1024))
        caustic.closeSubpath()
        c.clipped(to: caustic) {
            c.gradient(
                from: point(455, 398), to: point(632, 939),
                [
                    (0, ink(0x66F9FF, 0.37)), (0.72, ink(0x1479FF, 0.14)), (1, ink(0x222BB1, 0.25)),
                ])
            c.light(point(111, 758), 280, 0x80F9FF, 0.56)
        }

        let rim = CGMutablePath()
        rim.addPath(silhouette)
        rim.addPath(tile(inset: 10))
        c.clipped(to: rim) {
            c.gradient(
                from: point(413, 100), to: point(604, 914),
                [
                    (0, ink(0xFFFFFF, 0.85)), (0.26, ink(0xA9FFFF, 0.20)),
                    (0.71, ink(0x730AFF, 0.02)), (1, ink(0xD0F5FF, 0.55)),
                ])
        }
        c.outline(tile(inset: 1), width: 3, color: ink(0x003863, 0.24))
        c.outline(tile(inset: 9), width: 2, color: ink(0xFFFFFF, 0.23))
    }

    drawMonitor(c, pixels: pixels, scale: scale)
}

private func polygon(_ vertices: [CGPoint], closed: Bool = true) -> CGPath {
    let p = CGMutablePath()
    p.addLines(between: vertices)
    if closed { p.closeSubpath() }
    return p
}

private func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry), transform: nil)
}

extension CGContext {
    fileprivate func paint(_ path: CGPath, _ color: CGColor) {
        setFillColor(color)
        addPath(path)
        fillPath(using: .evenOdd)
    }

    fileprivate func plane(_ transform: CGAffineTransform, _ draw: () -> Void) {
        saveGState()
        concatenate(transform)
        draw()
        restoreGState()
    }

    fileprivate func printOnMetal(_ text: String, at baseline: CGPoint, size: CGFloat, bold: Bool = false) {
        saveGState()
        translateBy(x: baseline.x, y: baseline.y)
        scaleBy(x: 1, y: -1)
        textMatrix = .identity
        textPosition = .zero
        let font = NSFont.systemFont(ofSize: size, weight: bold ? .bold : .medium)
        let label = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.white])
        CTLineDraw(CTLineCreateWithAttributedString(label), self)
        restoreGState()
    }
}

// An orthographic projection of the Thunderbolt 3 model. Work in each face's local coordinates.
private func drawMonitor(_ c: CGContext, pixels: Int, scale: CGFloat) {
    let small = pixels <= 64
    let tiny = pixels <= 32
    let across = CGPoint(x: 0.9, y: 0.48)
    let along = CGPoint(x: 0.88, y: -0.49)
    let front = CGAffineTransform(a: across.x, b: across.y, c: 0, d: 1, tx: 205, ty: 445)
    let lid = CGAffineTransform(a: along.x, b: along.y, c: across.x, d: across.y, tx: 205, ty: 445)
    let side = CGAffineTransform(a: along.x, b: along.y, c: 0, d: 1, tx: 493, ty: 598.6)
    let outline = polygon([
        point(205, 445), point(590.44, 230.38), point(878.44, 383.98),
        point(878.44, 551.98), point(493, 766.6), point(205, 613),
    ])
    c.setLineJoin(.round)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -27 * scale), blur: scale * 38, color: ink(0x051747, 0.55))
    c.paint(outline, ink(0x4B515B))
    c.restoreGState()
    c.outline(outline, width: small ? 8 : 3, color: ink(0x16273F, 0.60))

    c.plane(side) {
        let wall = CGPath(rect: CGRect(x: 0, y: 0, width: 438, height: 168), transform: nil)
        c.clipped(to: wall) {
            c.gradient(
                from: point(0, 170), to: point(438, 0),
                [
                    (0, ink(0x515862)), (0.42, ink(0x797F89)), (0.83, ink(0x989FA7)), (1, ink(0xBDC6CF)),
                ])
            c.gradient(
                from: point(0, 0), to: point(0, 168),
                [
                    (0, ink(0xFFFFFF, 0.84)), (0.05, ink(0xF2F9FE, 0.08)),
                    (0.9, ink(0x102241, 0.1)), (1, ink(0x102553, 0.47)),
                ])
        }
        for x: CGFloat in [157, 276] {
            let r: CGFloat = tiny ? 22 : 17.5
            c.paint(oval(x, 86, r + 1, r + 1), ink(0xE2E7EF, 0.68))
            c.paint(oval(x, 84, r, r), ink(0x1B1F26))
            if !small {
                c.clipped(to: oval(x, 84, r - 2, r - 2)) {
                    c.gradient(
                        from: point(x - 12, 65), to: point(x + 10, 99),
                        [(0, ink(0x696D70)), (0.54, ink(0x25292E)), (1, ink(0x07090F))])
                }
                for direction: CGFloat in [-1, 1] {
                    c.outline(
                        polygon(
                            [point(x - 8, 84 - 8 * direction), point(x + 8, 84 + 8 * direction)], closed: false),
                        width: 5, color: ink(0x05060B))
                }
            }
        }
    }

    c.plane(front) {
        let face = CGPath(rect: CGRect(x: 0, y: 0, width: 320, height: 168), transform: nil)
        c.clipped(to: face) {
            c.gradient(
                from: point(20, 0), to: point(200, 195),
                [
                    (0, ink(0x8C939C)), (0.5, ink(0x575E67)), (1, ink(0x363E49)),
                ])
            c.light(point(68, 81), 100, 0x080D16, 0.78)
            if !small {
                let seam = CGPath(rect: CGRect(x: 6, y: 6, width: 308, height: 162), transform: nil)
                c.outline(seam, width: 3.3, color: ink(0x131923, 0.76))
                c.outline(
                    CGPath(rect: CGRect(x: 8, y: 8, width: 304, height: 160), transform: nil),
                    width: 1.7, color: ink(0xDAE6F2, 0.62))
            }
        }
        // HDMI Type A opening with chamfered lower corners and the contact tongue.
        let hdmi = polygon([
            point(184, 57), point(296, 57), point(296, 97), point(281, 114),
            point(199, 114), point(184, 97),
        ])
        c.outline(hdmi, width: tiny ? 20 : 11, color: ink(0x1D222B))
        c.outline(hdmi, width: tiny ? 15 : 6, color: ink(0xE6E8E7))
        c.paint(hdmi, ink(0x060B13))
        if !small {
            c.clipped(to: hdmi) {
                c.paint(
                    polygon([
                        point(184, 57), point(193, 57), point(193, 94), point(210, 114),
                        point(199, 114), point(184, 97),
                    ]), ink(0x92999D))
                c.paint(
                    polygon([point(208, 83), point(288, 83), point(288, 94), point(268, 104), point(195, 104)]),
                    ink(0x4A515C))
                c.paint(polygon([point(206, 82), point(282, 82), point(268, 96), point(194, 96)]), ink(0x1D2025))
                for i in 0..<10 {
                    let x = CGFloat(i) * 7.2 + 209
                    c.outline(
                        polygon([point(x, 83), point(x - 7, 90)], closed: false), width: 2.7, color: ink(0xF8D787))
                }
            }
        }
    }

    c.plane(lid) {
        let top = CGPath(rect: CGRect(x: 0, y: 0, width: 438, height: 320), transform: nil)
        c.clipped(to: top) {
            c.gradient(
                from: point(0, 40), to: point(421, 268),
                [
                    (0, ink(0xB9C7D0)), (0.24, ink(0x9AA3AB)), (0.72, ink(0x808890)), (1, ink(0xB0B5BC)),
                ])
            c.gradient(
                from: point(0, 0), to: point(0, 320),
                [
                    (0, ink(0xF5FFFE, 0.79)), (0.03, ink(0xE8F3FF, 0.03)), (0.55, ink(0x182639, 0.18)),
                    (0.976, ink(0x171C28, 0.10)), (0.995, ink(0xF4FAFD, 0.83)), (1, ink(0xFFFEFF, 0.7)),
                ])
        }
        c.outline(top, width: small ? 5 : 1.7, color: ink(0xF8FAFB, 0.84))
        if !small {
            c.printOnMetal("UltraStudio", at: point(86, 144), size: 33)
            c.outline(polygon([point(86, 157), point(355, 157)], closed: false), width: 2, color: ink(0xF2F7FA))
            c.printOnMetal("Monitor 3G", at: point(84, 206), size: 47, bold: true)
            if pixels >= 256 {
                c.plane(CGAffineTransform(translationX: 18, y: 24).rotated(by: .pi / 2)) {
                    c.printOnMetal("SDI OUT", at: point(0, 0), size: 17)
                    c.printOnMetal("HDMI OUT", at: point(155, 0), size: 17)
                }
                c.printOnMetal("Blackmagicdesign", at: point(217, 50), size: 18)
            }
        }
        if !tiny {
            for y: CGFloat in [20, 41, 62] {
                let badge = CGPath(
                    roundedRect: CGRect(x: 388, y: y, width: 16, height: 16),
                    cornerWidth: 4, cornerHeight: 4, transform: nil)
                c.outline(badge, width: 4, color: ink(0xFFAE36))
            }
            c.paint(
                polygon([
                    point(401, 136), point(384, 163), point(396, 163), point(388, 184),
                    point(409, 154), point(396, 154),
                ]), ink(0xFFFFFF))
        }
    }
    drawBNC(c, compact: small)
}

// The BNC socket is turned around the case's long axis. Axial highlights model polished metal.
private func drawBNC(_ c: CGContext, compact: Bool) {
    let axis = CGAffineTransform(a: 0.874, b: -0.486, c: 0.486, d: 0.874, tx: 184, ty: 597)
    let chrome: [(CGFloat, CGColor)] = [
        (0, ink(0x364656)), (0.09, ink(0xAAB7C3)), (0.22, ink(0xFAFFFF)),
        (0.36, ink(0xE2E4E6)), (0.41, ink(0x434851)), (0.53, ink(0x171B24)),
        (0.75, ink(0x8B8F92)), (0.81, ink(0xF3F5EF)), (0.95, ink(0x545961)), (1, ink(0x101622)),
    ]
    c.plane(axis) {
        func tube(_ x: CGFloat, _ end: CGFloat, _ radius: CGFloat) {
            let path = CGMutablePath()
            let a = radius * 0.6
            path.move(to: point(x, -radius))
            path.addLine(to: point(end, -radius))
            path.addCurve(
                to: point(end, radius), control1: point(end + a * 1.33, -radius),
                control2: point(end + a * 1.33, radius))
            path.addLine(to: point(x, radius))
            path.addCurve(
                to: point(x, -radius), control1: point(x + a * 1.33, radius),
                control2: point(x + a * 1.33, -radius))
            c.clipped(to: path) { c.gradient(from: point(0, -radius), to: point(0, radius), chrome) }
            c.clipped(to: oval(x, 0, a, radius)) {
                c.gradient(
                    from: point(x - a, -radius), to: point(x + a, radius),
                    [
                        (0, ink(0xA6B1B9)), (0.32, ink(0xFFFFFF)), (0.68, ink(0x767E87)), (1, ink(0xD4DADD)),
                    ])
            }
        }
        let nut = polygon([
            point(61, 0), point(78, -57), point(115, -57), point(135, 0),
            point(115, 57), point(78, 57),
        ])
        c.outline(nut, width: 6, color: ink(0x181B20))
        c.clipped(to: nut) { c.gradient(from: point(0, -57), to: point(0, 57), chrome) }
        tube(79, 90, 54)
        tube(62, 71, 48)
        tube(0, 64, compact ? 46 : 40)
        if !compact {
            c.paint(oval(26, -39, 8, 5), ink(0x282B30))
            let pin = CGPath(rect: CGRect(x: 20, y: -46, width: 12, height: 8), transform: nil)
            c.clipped(to: pin) { c.gradient(from: point(20, -46), to: point(32, -46), chrome) }
            c.paint(oval(26, -46, 6, 3), ink(0xFAFDFF))
        }
        let mouth = oval(0, 0, compact ? 19 : 21, compact ? 34 : 36)
        c.clipped(to: mouth) {
            c.gradient(
                from: point(-15, -37), to: point(4, 37),
                [
                    (0, ink(0x060A0F)), (0.46, ink(0x21242B)), (0.9, ink(0x67737F)), (1, ink(0xAAAEB3)),
                ])
            c.paint(oval(20, 0, 16, 27), ink(0x90969D))
            c.paint(oval(14, 0, 7, 11), ink(0xE4BA74))
            c.paint(oval(13, 0, 4, 7), ink(0x30241A))
        }
    }
}

// At menu-bar size an outline / filled pair remains distinct without depending on color.
private func menuTemplate(live: Bool) throws {
    let filename = live ? "MonitorLiveTemplate.pdf" : "MonitorTemplate.pdf"
    var box = CGRect(x: 0, y: 0, width: 23, height: 16)
    guard let c = CGContext(directory.appendingPathComponent(filename) as CFURL, mediaBox: &box, nil) else {
        throw CocoaError(.fileWriteUnknown)
    }
    c.beginPDFPage(nil)
    c.translateBy(x: 0, y: 16)
    c.scaleBy(x: 1, y: -1)
    c.setLineJoin(.round)
    c.setLineCap(.round)
    let black = CGColor(gray: 0, alpha: 1)
    let shell = CGPath(
        roundedRect: CGRect(x: 1, y: 4.7, width: 18.5, height: 9.8),
        cornerWidth: 1.8, cornerHeight: 1.8, transform: nil)
    let ridge = CGMutablePath()
    ridge.move(to: point(1.52, 5.22))
    ridge.addLine(to: point(4.3, 2.34))
    ridge.addQuadCurve(to: point(5.9, 1.65), control: point(5, 1.65))
    ridge.addLine(to: point(20.2, 1.65))
    ridge.addQuadCurve(to: point(22, 3.45), control: point(22, 1.65))
    ridge.addLine(to: point(22, 10.15))
    ridge.addQuadCurve(to: point(21.43, 11.6), control: point(22, 11.0))
    ridge.addLine(to: point(19, 13.97))
    c.outline(ridge, width: 1.25, color: black)
    c.outline(shell, width: 1.35, color: black)
    let sdi = oval(5.8, 9.6, 2.43, 2.43)
    let hdmi = polygon([
        point(10.75, 7.9), point(17, 7.9), point(17, 10.32),
        point(15.9, 11.48), point(11.85, 11.48), point(10.75, 10.32),
    ])
    if live {
        let face = CGMutablePath()
        face.addPath(shell)
        face.addPath(sdi)
        face.addPath(hdmi)
        c.paint(face, black)
        c.paint(oval(5.8, 9.6, 1, 1), black)
    } else {
        c.outline(sdi, width: 1.35, color: black)
        c.outline(hdmi, width: 1.25, color: black)
    }
    c.endPDFPage()
    c.closePDF()
}

private func png(size: Int) throws -> Data {
    let side = min(1024, size * 4)
    func bitmap(_ n: Int) -> CGContext {
        CGContext(
            data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
            space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }
    let c = bitmap(side)
    let scale = CGFloat(side) / 1024
    c.translateBy(x: 0, y: CGFloat(side))
    c.scaleBy(x: scale, y: -scale)
    drawIcon(c, pixels: size, scale: scale)
    var image = c.makeImage()!
    if side > size {
        let target = bitmap(size)
        target.interpolationQuality = .high
        target.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
        image = target.makeImage()!
    }
    return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
}

private func build() throws {
    let iconset = directory.appendingPathComponent("FrameBridge-\(UUID().uuidString).iconset")
    try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: iconset) }
    for size in [16, 32, 128, 256, 512] {
        for factor in 1...2 {
            let data = try png(size: size * factor)
            let suffix = factor == 1 ? "" : "@2x"
            let name = "icon_\(size)x\(size)\(suffix).png"
            try data.write(to: iconset.appendingPathComponent(name))
            if size * factor == 1024 {
                try data.write(to: directory.appendingPathComponent("Preview.png"), options: .atomic)
            }
        }
    }
    let iconutil = Process()
    iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    iconutil.arguments = [
        "--convert", "icns", iconset.path, "--output", directory.appendingPathComponent("AppIcon.icns").path,
    ]
    try iconutil.run()
    iconutil.waitUntilExit()
    guard iconutil.terminationStatus == 0 else { throw CocoaError(.fileWriteUnknown) }
}

try build()
try menuTemplate(live: false)
try menuTemplate(live: true)
