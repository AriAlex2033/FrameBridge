import AppKit
import CoreMedia
import CoreVideo
import Darwin
import Hardware
import QuartzCore
import VirtualDesktop

private struct TestFailure: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

private func ms(_ value: Double) -> String { String(format: "%.2f", value) }

extension NSScreen {
  fileprivate var testID: CGDirectDisplayID {
    deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID ?? 0
  }
}

// Online displays include mirror destinations that NSScreen omits.
private func online() throws -> Set<CGDirectDisplayID> {
  var count: UInt32 = 0
  guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else {
    throw TestFailure("无法读取在线屏幕。")
  }
  let capacity = count + 8
  var ids = [CGDirectDisplayID](repeating: 0, count: Int(capacity))
  guard CGGetOnlineDisplayList(capacity, &ids, &count) == .success, count < capacity else {
    throw TestFailure("无法确认屏幕列表。")
  }
  return Set(ids.prefix(Int(count)))
}

private func isBridge(_ id: CGDirectDisplayID) -> Bool {
  CGDisplayVendorNumber(id) == 0x4642 && CGDisplayModelNumber(id) == 0x1080
    && CGDisplaySerialNumber(id) == 1
}

// 16-bit counter + salted 16-bit checksum. Retain timings only, never images.
private func host() -> Double { CMClockGetTime(CMClockGetHostTimeClock()).seconds }
private final class FrameGate: @unchecked Sendable {
  let primary = CGMainDisplayID()
  let nonce = UInt32.random(in: 1...65535)
  let lock = NSLock()
  var allowed: CGDirectDisplayID?
  var failure: String?
  var times: [Double] = [0]
  var received = [(Int, Double, Double)]()
  var windowStart = 0.0, windowEnd = 0.0
  var lastSent = 0
  var invalid = 0
  func stop(_ reason: String) {
    lock.withLock {
      allowed = nil
      if failure == nil { failure = reason }
    }
  }
  func close() { lock.withLock { allowed = nil } }
  func begin(_ id: CGDirectDisplayID, duration: Double) {
    lock.withLock {
      allowed = id
      windowStart = host() + 1.0
      windowEnd = windowStart + duration
    }
  }
  func check(_ id: CGDirectDisplayID) throws {
    if let problem = lock.withLock({ failure }) { throw TestFailure(problem) }
    guard CGMainDisplayID() == primary, id != primary, FBDesktopIsExtended(id) else {
      throw TestFailure("检测到映桥屏变化。")
    }
  }
  func encode(_ id: Int) -> UInt32 {
    let low = UInt32(truncatingIfNeeded: id) & 65535
    return low | (((low &* 41719 &+ nonce) & 0xffff) << 16)
  }
  func tick() -> UInt32 {
    lock.withLock {
      let i = times.count
      times.append(host())
      return encode(i)
    }
  }
  func decode(_ b: CVPixelBuffer) -> Int? {
    guard CVPixelBufferGetWidth(b) == 1920, CVPixelBufferGetHeight(b) == 1080,
      CVPixelBufferGetPixelFormatType(b) == kCVPixelFormatType_32BGRA,
      CVPixelBufferLockBaseAddress(b, .readOnly) == kCVReturnSuccess
    else { return nil }
    defer { CVPixelBufferUnlockBaseAddress(b, .readOnly) }
    guard let base = CVPixelBufferGetBaseAddress(b) else { return nil }
    let pixels = base.assumingMemoryBound(to: UInt8.self)
    let pitch = CVPixelBufferGetBytesPerRow(b)
    var code: UInt32 = 0
    for i in 0..<32 {
      let x = 192 + 48 * i + 24
      var votes = 0
      for y in [534, 540, 546] {
        let v = pixels[y * pitch + 4 * x + 1]
        if v > 180 { votes += 1 }
        if v < 70 { votes -= 1 }
      }
      guard votes != 0 else { return nil }
      if votes > 0 { code |= UInt32(1) << i }
    }
    let id = Int(code & 0xffff)
    return id > 0 && encode(id) == code ? id : nil
  }
  func push(_ b: CVPixelBuffer, _ bt: Bool, _ pts: Double) {
    let arrived = host()
    guard let id = lock.withLock({ allowed }) else { return }
    guard CGMainDisplayID() == primary, id != primary, FBDesktopIsExtended(id) else {
      stop("拦截来源变更后的画面。")
      return
    }
    let number = decode(b)
    lock.withLock {
      guard allowed == id, arrived >= windowStart, arrived < windowEnd else { return }
      guard let number, number < times.count else {
        invalid += 1
        return
      }
      received.append((number, pts, arrived))
      if number > lastSent {
        fbPushTimed(b, bt, times[number])
        lastSent = number
      }
    }
  }
  func report() throws {
    try lock.withLock {
      let elapsed = windowEnd - windowStart
      let drawn = times.filter { $0 >= windowStart && $0 < windowEnd }.count
      var last = 0
      var dup = 0
      var back = 0
      var t = [Double]()
      var callback = [Double]()
      var gaps = [Double]()
      var delivery = [Double]()
      var prev = 0.0
      for (number, pts, arrival) in received {
        if number == last {
          dup += 1
          continue
        }
        if number < last {
          back += 1
          continue
        }
        last = number
        let stamp = times[number]
        t.append((arrival - stamp) * 1000)
        callback.append((pts - stamp) * 1000)
        delivery.append((arrival - pts) * 1000)
        if prev > 0 { gaps.append((arrival - prev) * 1000) }
        prev = arrival
      }
      print(
        "seconds=\(ms(elapsed)) ticks=\(drawn) drawnHz=\(ms(Double(drawn)/elapsed)) received=\(received.count) unique=\(t.count) uniqueHz=\(ms(Double(t.count)/elapsed)) duplicates=\(dup) stale=\(back) invalid=\(invalid)"
      )
      for (label, a) in [
        ("markToSinkMs", t), ("markToCallbackMs", callback), ("callbackToSinkMs", delivery),
        ("uniqueGapMs", gaps),
      ] where !a.isEmpty {
        let v = a.sorted()
        let n = Double(v.count)
        func p(_ f: Double) -> String { ms(v[Int(ceil(n * f)) - 1]) }
        print(
          "\(label) min=\(ms(v.first!)) mean=\(ms(v.reduce(0,+)/n)) p50=\(p(0.50)) p95=\(p(0.95)) p99=\(p(0.99)) max=\(ms(v.last!))"
        )
      }
      guard t.count > 3 else { throw TestFailure("有效条码太少。") }
    }
  }
}
@MainActor private final class Marker: NSView, NSWindowDelegate {
  var target: CGDirectDisplayID = 0
  var lostScreen: (() -> Void)?
  var gate: FrameGate?
  var bars = [CALayer]()
  func start(_ gate: FrameGate) {
    self.gate = gate
    wantsLayer = true
    layer?.backgroundColor = NSColor.black.cgColor
    let scale = bounds.width / 1920
    for i in 0..<32 {
      let stripe = CALayer()
      stripe.frame = CGRect(
        x: CGFloat(192 + 48 * i) * scale, y: bounds.midY - 12 * scale, width: 48 * scale,
        height: 24 * scale)
      stripe.backgroundColor = NSColor.white.cgColor
      layer?.addSublayer(stripe)
      bars.append(stripe)
    }
  }
  func windowDidChangeScreen(_ notification: Notification) {
    guard let window, window.isVisible else { return }
    if window.screen?.testID != target || !FBDesktopIsExtended(target) {
      window.orderOut(nil)
      lostScreen?()
    }
  }
  @objc func refresh(_ sender: CADisplayLink) {
    guard let gate, window?.screen?.testID == target else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    let code = gate.tick()
    for i in 0..<32 { bars[i].isHidden = code & (1 << i) == 0 }
    CATransaction.commit()
  }
}
@main @MainActor
struct LatencyCheck {
  static func main() {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let gate = FrameGate()
    let signals = [SIGINT, SIGTERM, SIGHUP].map { number -> DispatchSourceSignal in
      Darwin.signal(number, SIG_IGN)
      let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
      source.setEventHandler { gate.stop("测试已中断，正在释放资源。") }
      source.resume()
      return source
    }
    Task { @MainActor in
      let ok = await run(gate)
      print(ok ? "PASS" : "FAIL")
      fflush(stdout)
      exit(ok ? 0 : 1)
    }
    withExtendedLifetime(signals) { app.run() }
  }

  private static func run(_ gate: FrameGate) async -> Bool {
    let args = CommandLine.arguments
    let mode = args.dropFirst(3).first ?? "low"
    guard args.count <= 4, ["low", "normal"].contains(mode), let duration = Double(args.dropFirst(2).first ?? "6"),
      (1...90).contains(duration), let rate = Int32(args.dropFirst().first ?? "60"),
      [Int32(24), 30, 50, 5994, 60].contains(rate)
    else {
      print("Usage: Scripts/test-latency.sh --marker [24|30|50|5994|60] [seconds] [low|normal]")
      return false
    }
    guard DesktopSource.authorized else {
      print("未获得屏幕录制权限。")
      return false
    }
    fbSetLowLatency(mode == "low")
    print("mode preference", mode)
    let activity = ProcessInfo.processInfo.beginActivity(
      options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
      reason: "FrameBridge latency A/B")
    defer { ProcessInfo.processInfo.endActivity(activity) }
    let source = DesktopSource()
    var owned: CGDirectDisplayID?
    var window: NSWindow?
    var passed = false
    do {
      let before = try online()
      print(
        "rate=\(rate) before=\(before.count) main=\(gate.primary) warmup=1s measure=\(duration)s")
      guard !before.contains(where: isBridge) else {
        throw TestFailure("检测到既有映桥显示器，不能确认本次测试屏的归属。")
      }
      try await source.start(
        fps: rate == 5994 ? 60000.0 / 1001.0 : Double(rate),
        onFrame: { gate.push($0, $1, $2) },
        onError: { gate.stop($0) })
      let added = try online().subtracting(before).filter(isBridge)
      guard added.count == 1, let id = added.first else {
        throw TestFailure("无法确认新建的独立映桥屏，停止测试。")
      }
      owned = id
      try gate.check(id)
      guard source.color.display?.displayID == id else {
        throw TestFailure("当前采集源与新建的映桥屏不一致，未开启硬件输出。")
      }
      guard let screen = NSScreen.screens.first(where: { $0.testID == id }),
        !NSScreen.screens.contains(where: {
          $0.testID != id && !$0.frame.intersection(screen.frame).isEmpty
        })
      else {
        throw TestFailure("独立屏坐标不可用或与其他屏幕重叠。")
      }
      let marker = Marker(frame: NSRect(origin: .zero, size: screen.frame.size))
      marker.target = id
      marker.start(gate)
      marker.lostScreen = { gate.stop("测试窗口已离开映桥扩展屏。") }
      let w = NSWindow(
        contentRect: marker.bounds, styleMask: .borderless, backing: .buffered,
        defer: false, screen: screen)
      window = w
      w.isReleasedWhenClosed = false
      w.ignoresMouseEvents = true
      w.animationBehavior = .none
      w.level = .floating
      w.contentView = marker
      w.delegate = marker
      w.setFrame(screen.frame, display: false)
      try gate.check(id)
      guard w.frame == screen.frame else { throw TestFailure("测试窗口未能定位在扩展屏上。") }
      w.orderFrontRegardless()
      print("independent=true id=\(id) mainStable=\(gate.primary == CGMainDisplayID())")

      guard let primary = NSScreen.screens.first(where: { $0.testID == gate.primary }) else {
        throw TestFailure("找不到主屏。")
      }
      let link = primary.displayLink(target: marker, selector: #selector(Marker.refresh(_:)))
      defer { link.invalidate() }
      let state = fbStart(rate, false)
      guard state.result == FBSuccess else { throw TestFailure("hardware code=\(state.code)") }
      defer {
        gate.close()
        let status = fbStop()
        if status != 0 {
          passed = false
          print("stop failed", status)
        }
      }
      guard state.actualRate == rate, state.progressive, rate <= 30 || state.levelA else {
        throw TestFailure("逐行输出制式不符。")
      }
      print("mode", state.actualRate, state.progressive, state.levelA)
      gate.begin(id, duration: duration)
      link.add(to: .main, forMode: .common)
      var snapshot: (UInt64, UInt64, UInt64, UInt64)?
      while host() < gate.windowEnd {
        if snapshot == nil && host() >= gate.windowStart {
          snapshot = (fbCount(), fbLate(), fbDropped(), fbSkipped())
        }
        try gate.check(id)
        guard source.color.display?.displayID == id, w.screen?.testID == id, w.frame == screen.frame
        else { throw TestFailure("拓扑发生变化。") }
        try await Task.sleep(for: .milliseconds(40))
      }
      gate.close()
      try gate.report()
      let end = (fbCount(), fbLate(), fbDropped(), fbSkipped())
      try await Task.sleep(for: .milliseconds(220))
      let lat = fbLatency()
      guard lat.count > 3, fbFailure() == 0, snapshot != nil else {
        throw TestFailure("未收到有效的上屏卡回执。")
      }
      if let (c, l, d, s) = snapshot {
        print(
          "end depth", lat.depth, "samples", lat.count, "hz", ms(Double(end.0 - c) / duration),
          "late", end.1 - l, "dropped", end.2 - d, "skipped", end.3 - s)
        print(
          "markToCompletionMs mean", ms(lat.meanMs), "p50", lat.p50Ms, "p95", lat.p95Ms, "max",
          ms(lat.maxMs), "ageWhenQueued", ms(lat.captureToPushMs + lat.pushToScheduleMs),
          "completion", ms(lat.scheduleToCompletionMs))
      }
      try gate.check(id)
      passed = true
    } catch {
      print("STOP \(error.localizedDescription)")
    }
    gate.close()
    window?.orderOut(nil)
    window?.close()
    window = nil
    await source.stop()
    if let id = owned {
      for _ in 0..<40 {
        if (try? online().contains(id)) == false
          && !NSScreen.screens.contains(where: { $0.testID == id })
        {
          break
        }
        try? await Task.sleep(for: .milliseconds(100))
      }
    }
    let removed =
      owned.map { id in
        (try? online().contains(id)) == false
          && !NSScreen.screens.contains(where: { $0.testID == id })
      } ?? false
    let stable = gate.primary == CGMainDisplayID()
    print("ownScreenRemoved=\(removed) mainStable=\(stable) after=\(NSScreen.screens.count)")
    return passed && removed && stable
  }

}
