// Draws the Ebbly app icon: `swift tools/make-icon.swift <output.iconset>`
// "Ebb" (the tide going out): ocean-blue background, a crescent moon that drives the tide,
// and three waves stepping down from back to front, like open apps and memory receding.

import AppKit

func wavePath(in rect: NSRect, baseline: CGFloat, amplitude: CGFloat, wavelength: CGFloat,
              phase: CGFloat) -> NSBezierPath {
    let path = NSBezierPath()
    path.move(to: NSPoint(x: rect.minX, y: rect.minY))
    var x = rect.minX
    while x <= rect.maxX {
        let y = baseline + amplitude * sin((x - rect.minX) / wavelength * 2 * .pi + phase)
        path.line(to: NSPoint(x: x, y: y))
        x += rect.width / 200
    }
    path.line(to: NSPoint(x: rect.maxX, y: rect.minY))
    path.close()
    return path
}

func crestPath(in rect: NSRect, baseline: CGFloat, amplitude: CGFloat, wavelength: CGFloat,
               phase: CGFloat) -> NSBezierPath {
    let path = NSBezierPath()
    var x = rect.minX
    path.move(to: NSPoint(x: x, y: baseline + amplitude * sin(phase)))
    while x <= rect.maxX {
        path.line(to: NSPoint(x: x, y: baseline + amplitude * sin((x - rect.minX) / wavelength * 2 * .pi + phase)))
        x += rect.width / 200
    }
    return path
}

func drawIcon(size: CGFloat) -> NSImage {
    NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
        let s = size / 1024
        // macOS icon grid: 824 px body, 100 px margin
        let body = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
        let squircle = NSBezierPath(roundedRect: body, xRadius: 185 * s, yRadius: 185 * s)

        // Shadow
        NSGraphicsContext.current?.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
        shadow.shadowBlurRadius = 24 * s
        shadow.shadowOffset = NSSize(width: 0, height: -10 * s)
        shadow.set()
        NSColor.black.setFill()
        squircle.fill()
        NSGraphicsContext.current?.restoreGraphicsState()

        NSGraphicsContext.current?.saveGraphicsState()
        squircle.addClip()

        // Sky: light dusk blue to deeper blue
        NSGradient(colors: [
            NSColor(srgbRed: 0.56, green: 0.86, blue: 0.98, alpha: 1),
            NSColor(srgbRed: 0.28, green: 0.62, blue: 0.92, alpha: 1),
        ])!.draw(in: body, angle: -90)

        // Crescent moon: a circle minus an offset circle
        let moonCenter = NSPoint(x: 676 * s, y: 716 * s)
        let r: CGFloat = 92 * s
        let haloR = r * 2.1
        NSGradient(colorsAndLocations: (NSColor.white.withAlphaComponent(0.32), 0),
                   (NSColor.white.withAlphaComponent(0.1), 0.45), (NSColor.white.withAlphaComponent(0), 0.85))!
            .draw(in: NSBezierPath(ovalIn: NSRect(x: moonCenter.x - haloR, y: moonCenter.y - haloR,
                                                  width: 2 * haloR, height: 2 * haloR)),
                  relativeCenterPosition: .zero)
        NSGraphicsContext.current?.saveGraphicsState()
        let cutout = NSBezierPath(rect: body)
        cutout.appendOval(in: NSRect(x: moonCenter.x - r + 48 * s, y: moonCenter.y - r + 30 * s,
                                     width: 2 * r, height: 2 * r))
        cutout.windingRule = .evenOdd
        cutout.addClip()
        NSColor(srgbRed: 1, green: 0.97, blue: 0.86, alpha: 1).setFill()
        NSBezierPath(ovalIn: NSRect(x: moonCenter.x - r, y: moonCenter.y - r, width: 2 * r, height: 2 * r)).fill()
        NSGraphicsContext.current?.restoreGraphicsState()

        // Waves: back to front, each lower than the last (the tide receding)
        let waves: [(baseline: CGFloat, amp: CGFloat, length: CGFloat, phase: CGFloat, top: NSColor, bottom: NSColor)] = [
            (590, 24, 300, 0.6,
             NSColor(srgbRed: 0.36, green: 0.66, blue: 0.94, alpha: 1), NSColor(srgbRed: 0.24, green: 0.52, blue: 0.86, alpha: 1)),
            (480, 28, 340, 2.4,
             NSColor(srgbRed: 0.17, green: 0.47, blue: 0.84, alpha: 1), NSColor(srgbRed: 0.10, green: 0.34, blue: 0.70, alpha: 1)),
            (370, 32, 380, 4.1,
             NSColor(srgbRed: 0.07, green: 0.30, blue: 0.66, alpha: 1), NSColor(srgbRed: 0.03, green: 0.15, blue: 0.42, alpha: 1)),
        ]
        for (i, w) in waves.enumerated() {
            let fill = wavePath(in: body, baseline: w.baseline * s, amplitude: w.amp * s,
                                wavelength: w.length * s, phase: w.phase)
            NSGraphicsContext.current?.saveGraphicsState()
            let lift = NSShadow()
            lift.shadowColor = NSColor.black.withAlphaComponent(0.18)
            lift.shadowBlurRadius = 16 * s
            lift.shadowOffset = NSSize(width: 0, height: 6 * s)
            lift.set()
            w.top.setFill()
            fill.fill()
            NSGraphicsContext.current?.restoreGraphicsState()
            NSGradient(colors: [w.top, w.bottom])!.draw(in: fill, angle: -90)

            // Foam: a white crest line, strongest on the front wave
            let crest = crestPath(in: body, baseline: w.baseline * s, amplitude: w.amp * s,
                                  wavelength: w.length * s, phase: w.phase)
            crest.lineWidth = CGFloat(10 + i * 4) * s
            crest.lineCapStyle = .round
            crest.lineJoinStyle = .round
            NSColor.white.withAlphaComponent([0.45, 0.7, 0.95][i]).setStroke()
            crest.stroke()
        }

        // Soft highlight from the top
        NSGradient(colors: [NSColor.white.withAlphaComponent(0.16), NSColor.white.withAlphaComponent(0)])!
            .draw(in: NSRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), angle: -90)

        NSGraphicsContext.current?.restoreGraphicsState()
        return true
    }
}

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = CGFloat(base * scale)
        let image = drawIcon(size: px)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(px), pixelsHigh: Int(px),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
        NSGraphicsContext.restoreGraphicsState()
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(name))
    }
}
