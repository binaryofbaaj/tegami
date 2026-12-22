import Foundation

typealias RGB = (Double, Double, Double)

// ---------------------------------------------------------------- a pixel layer, two pixels to a cell

struct Pix {
    let w: Int, h: Int
    var px: [RGB]
    init(_ w: Int, _ h: Int, _ fill: RGB) { self.w = w; self.h = h; px = Array(repeating: fill, count: w * h) }

    mutating func blend(_ x: Int, _ y: Int, _ c: RGB, _ a: Double = 1) {
        guard x >= 0, y >= 0, x < w, y < h, a > 0 else { return }
        px[y * w + x] = a >= 1 ? c : mix3(px[y * w + x], c, a)
    }
    mutating func rect(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ c: RGB, _ a: Double = 1) {
        guard x1 > x0, y1 > y0 else { return }
        for y in Int(y0.rounded())..<Int(y1.rounded()) { for x in Int(x0.rounded())..<Int(x1.rounded()) { blend(x, y, c, a) } }
    }
    mutating func disc(_ cx: Double, _ cy: Double, _ r: Double, _ c: RGB, _ a: Double = 1) {
        guard r > 0 else { return }
        for y in Int(cy - r - 1)...Int(cy + r + 1) { for x in Int(cx - r - 1)...Int(cx + r + 1) {
            let d = hypot(Double(x) + 0.5 - cx, Double(y) + 0.5 - cy)
            if d < r { blend(x, y, c, a * min(1, (r - d) * 1.5)) }
        }}
    }
    mutating func line(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ c: RGB, _ a: Double = 1) {
        let n = Int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in 0...n { let t = Double(i) / Double(n); blend(Int(x0 + (x1 - x0) * t), Int(y0 + (y1 - y0) * t), c, a) }
    }
    // A filled triangle (for the flap).
    mutating func triangle(_ a: (Double, Double), _ b: (Double, Double), _ c: (Double, Double), _ col: RGB, _ alpha: Double = 1) {
        let minY = Int(min(a.1, b.1, c.1)), maxY = Int(max(a.1, b.1, c.1)), minX = Int(min(a.0, b.0, c.0)), maxX = Int(max(a.0, b.0, c.0))
        func side(_ p: (Double, Double), _ q: (Double, Double), _ r: (Double, Double)) -> Double { (p.0 - r.0) * (q.1 - r.1) - (q.0 - r.0) * (p.1 - r.1) }
        guard maxY >= minY, maxX >= minX else { return }
        for y in minY...maxY { for x in minX...maxX {
            let p = (Double(x) + 0.5, Double(y) + 0.5)
            let d1 = side(p, a, b), d2 = side(p, b, c), d3 = side(p, c, a)
            if !((d1 < 0 || d2 < 0 || d3 < 0) && (d1 > 0 || d2 > 0 || d3 > 0)) { blend(x, y, col, alpha) }
        }}
    }
    func into(_ c: inout Canvas, rows: Int) {
        for y in 0..<min(rows, h / 2) { for x in 0..<min(c.w, w) {
            let top = px[(y * 2) * w + x], bottom = px[(y * 2 + 1) * w + x]
            c.sky(x, y, bottom)
            c.put(x, y, "▀", r: top.0, g: top.1, b: top.2, fallback: xterm(top, x, y * 2))
        }}
    }
}

// ---------------------------------------------------------------- the desk and the envelopes

private func desk(_ p: inout Pix, lamp: Double) {
    for y in 0..<p.h { for x in 0..<p.w {
        let grain = fbm(Double(x) / 40, Double(y) / 3, 5, octaves: 3)
        var c: RGB = mix3((54, 34, 22), (82, 54, 34), grain)
        let warp = fbm(Double(x) / 90, Double(y) / 24, 6, octaves: 2) * 9
        if abs(sin((Double(y) + warp) / 2.3)) < 0.1 { c = mix3(c, (40, 24, 16), 0.45) } // long wavy grain
        // a warm pool of lamplight from the top
        let d = hypot((Double(x) - Double(p.w) * 0.5) / Double(p.w), (Double(y) + Double(p.h) * 0.3) / Double(p.h) * 0.8)
        let warm = max(0, 1 - d * 1.3) * lamp
        c = mix3((c.0 * 0.55, c.1 * 0.55, c.2 * 0.55), (c.0 * 1.25, c.1 * 1.12, c.2 * 0.95), warm)
        p.px[y * p.w + x] = c
    }}
}

struct EnvelopeState {
    var crack = 0.0   // 0 sealed … 1 the seal broken apart
    var flap = 0.0    // 0 closed … 1 open
    var letter = 0.0  // 0 inside … 1 out
    var lift = 0.0    // raised when chosen
    var glow = 0.0    // a letter that's ready
}

private func envelope(_ p: inout Pix, x: Double, y: Double, w ew: Double, h eh: Double, wax: RGB, s: EnvelopeState, seed: Int) {
    let y = y - s.lift * 3
    let paper: RGB = (232, 220, 196), shade: RGB = (206, 192, 166), edge: RGB = (170, 154, 128)
    if s.glow > 0 { // a soft warm glow around a letter that's ready
        for yy in Int(y - 10)...Int(y + eh + 10) { for xx in Int(x - 10)...Int(x + ew + 10) {
            let dx = max(x - Double(xx), 0, Double(xx) - (x + ew)), dy = max(y - Double(yy), 0, Double(yy) - (y + eh))
            let d = hypot(dx, dy)
            if d > 0 { p.blend(xx, yy, (255, 206, 130), s.glow * 0.4 * exp(-d / 3.5)) }
        }}
    }
    p.rect(x + 2, y + 3, x + ew + 2, y + eh + 3, (20, 12, 8), 0.45) // shadow
    let tipY = y + eh * 0.55
    let flapTip = y + eh * 0.55 - s.flap * eh * 1.1 // the flap swings up and over
    if s.flap > 0.5 { p.triangle((x, y), (x + ew, y), (x + ew / 2, flapTip), mix3(paper, shade, 0.5)) } // opened flap, inside showing
    p.rect(x, y, x + ew, y + eh, paper)
    if s.flap > 0 { p.triangle((x + 1, y + 1), (x + ew - 1, y + 1), (x + ew / 2, y + eh * 0.5), (120, 100, 80)) } // the dark inside
    if s.letter > 0 { // the letter rising out
        let ly = y + 2 - s.letter * eh * 0.85
        p.rect(x + ew * 0.08, ly, x + ew * 0.92, y + eh * 0.6, (248, 244, 232))
        for k in 0..<5 { let yy = ly + 3 + Double(k) * 2; if yy < y + 1 { p.line(x + ew * 0.16, yy, x + ew * (0.6 + hash(k, seed, 3) * 0.25), yy, (150, 140, 128)) } }
    }
    // the front: the lower and side folds
    p.triangle((x, y + eh), (x + ew, y + eh), (x + ew / 2, y + eh * 0.42), mix3(paper, shade, 0.25))
    p.line(x, y + eh - 1, x + ew / 2, y + eh * 0.42, edge, 0.5); p.line(x + ew - 1, y + eh - 1, x + ew / 2, y + eh * 0.42, edge, 0.5)
    if s.flap <= 0.5 { // the closed flap, folded down over the front
        let tip = s.flap == 0 ? tipY : y + eh * 0.55 * (1 - s.flap * 2)
        p.triangle((x, y), (x + ew, y), (x + ew / 2, tip), paper)
        p.line(x, y, x + ew / 2, tip, edge, 0.8); p.line(x + ew - 1, y, x + ew / 2, tip, edge, 0.8)
    }
    for xx in stride(from: x, to: x + ew, by: 1) { p.blend(Int(xx), Int(y + eh - 1), edge, 0.6) }
    // the wax seal on the flap's tip, breaking in two
    if s.crack < 1 && s.flap < 0.3 {
        let r = max(2.2, ew * 0.1), cx = x + ew / 2, cy = tipY - 1, apart = s.crack * r * 1.4
        for half in [-1.0, 1.0] where s.crack > 0 || half < 0 {
            let ox = s.crack > 0 ? half * apart : 0
            for yy in Int(cy - r - 1)...Int(cy + r + 1) { for xx in Int(cx - r - 1)...Int(cx + r + 1) {
                let dx = Double(xx) + 0.5 - cx, dy = Double(yy) + 0.5 - cy
                let wobble = r * (1 + 0.12 * (noise(atan2(dy, dx) * 2, 0, seed) - 0.5))
                let d = hypot(dx, dy)
                guard d < wobble else { continue }
                if s.crack > 0 && (half < 0 ? dx > sin(dy) * 0.6 : dx <= sin(dy) * 0.6) { continue }
                var c = wax
                if d < r * 0.72 && d > r * 0.55 { c = (wax.0 * 0.7, wax.1 * 0.7, wax.2 * 0.7) } // the pressed ring
                if dx < 0 && dy < 0 && d < r * 0.5 { c = mix3(c, (255, 230, 210), 0.18) }     // a highlight
                p.blend(xx + Int(ox), yy + Int(s.crack * 2), c, s.crack > 0.6 ? 1 - (s.crack - 0.6) * 2.5 : 1)
            }}
        }
    }
}

// ---------------------------------------------------------------- views

private func home(w: Int, h: Int, letters: [Letter], chosen: Int, now: Double, t: Double, live: Bool, note: String?) -> Canvas {
    var c = Canvas(w, h)
    let rows = h - 4
    var p = Pix(w, rows * 2, (0, 0, 0))
    desk(&p, lamp: 0.9)
    let sealed = letters.filter { $0.opened == nil }
    let shown = Array(sealed.prefix(max(1, min(5, (w - 4) / 22))))
    if shown.isEmpty {
        c.text(2, rows + 1, "No letters waiting. Write one to the person you'll be:  tegami write", 187)
    }
    let ew = min(36.0, Double(w - 6) / Double(max(1, shown.count)) - 6), eh = (ew * 0.62).rounded()
    let gap = (Double(w) - ew * Double(shown.count)) / Double(shown.count + 1)
    for (i, l) in shown.enumerated() {
        let x = gap + Double(i) * (ew + gap), y = Double(p.h) * 0.5 - eh / 2 + (i % 2 == 0 ? -2 : 2)
        var s = EnvelopeState()
        s.lift = i == chosen ? 1 : 0
        if l.due(now) { s.glow = 0.6 + 0.4 * sin(t * 2) }
        envelope(&p, x: x, y: y, w: ew, h: eh, wax: Wax.all[l.seal % Wax.all.count].rgb, s: s, seed: seedOf(l.id))
    }
    p.into(&c, rows: rows)
    // a label under each envelope
    for (i, l) in shown.enumerated() {
        let x = Int(gap + Double(i) * (ew + gap)), y = Int((Double(p.h) * 0.5 + eh / 2 + 4) / 2) + 1
        let first = l.due(now) ? "ready to open" : "opens in \(span(l.opens - now))"
        let second = l.due(now) ? "written \(span(now - l.written)) ago" : longDate(l.opens)
        let col: UInt8 = l.due(now) ? 222 : i == chosen ? 230 : 180
        if y < rows {
            c.text(x + max(0, (Int(ew) - first.count) / 2), y, first, col)
            if y + 1 < rows { c.text(x + max(0, (Int(ew) - second.count) / 2), y + 1, second, 137) }
        }
    }
    let ready = sealed.filter { $0.due(now) }.count, waiting = sealed.count - ready
    var status = "手紙 tegami · "
    status += ready > 0 ? "\(ready) letter\(ready == 1 ? " is" : "s are") ready to open" : waiting > 0 ? "\(waiting) letter\(waiting == 1 ? "" : "s") sealed" : "an empty box"
    if sealed.count > shown.count { status += " · \(sealed.count - shown.count) more in the box" }
    c.text(2, h - 2, note ?? status, note == nil ? 250 : 223)
    if live {
        let keys = sealed.isEmpty ? "q quit" : "←→ choose · enter open · q quit"
        c.text(w - keys.count - 2, h - 1, keys, 240)
    }
    return c
}

private func opening(w: Int, h: Int, letter: Letter, t: Double) -> Canvas {
    var c = Canvas(w, h)
    var p = Pix(w, h * 2, (0, 0, 0))
    desk(&p, lamp: 1)
    let ew = min(60.0, Double(w) * 0.5), eh = (ew * 0.62).rounded()
    var s = EnvelopeState()
    s.crack = max(0, min(1, (t - 0.3) / 0.9))
    s.flap = max(0, min(1, (t - 1.2) / 0.8))
    s.letter = max(0, min(1, (t - 2.0) / 1.0))
    envelope(&p, x: (Double(w) - ew) / 2, y: Double(h * 2) * 0.56 - eh / 2, w: ew, h: eh, wax: Wax.all[letter.seal % Wax.all.count].rgb, s: s, seed: seedOf(letter.id))
    p.into(&c, rows: h)
    return c
}

private func wrap(_ text: String, _ width: Int) -> [String] {
    var out: [String] = []
    for para in text.components(separatedBy: "\n") {
        var line = ""
        for word in para.split(separator: " ", omittingEmptySubsequences: false) {
            if !line.isEmpty && Canvas.width(line) + 1 + Canvas.width(String(word)) > width { out.append(line); line = "" }
            line += (line.isEmpty ? "" : " ") + word
        }
        out.append(line)
    }
    return out
}

private func reading(w: Int, h: Int, letter: Letter, shown chars: Int, scroll: Int, now: Double, live: Bool) -> Canvas {
    var c = Canvas(w, h)
    var p = Pix(w, h * 2, (0, 0, 0))
    desk(&p, lamp: 0.7)
    p.into(&c, rows: h)
    let pw = min(72, w - 6), px0 = (w - pw) / 2, inner = pw - 8
    let header = longDate(letter.written)
    var lines = ["", String(repeating: " ", count: max(0, inner - header.count)) + header, ""] + wrap(letter.text, inner) + [""]
    let total = lines.count
    // the typewriter: only the first `chars` characters have arrived
    var left = chars
    lines = lines.map { l in
        let n = l.count
        defer { left -= n + 1 }
        return left >= n ? l : String(l.prefix(max(0, left)))
    }
    let top = 1, room = h - 4
    let first = max(0, min(scroll, total - room))
    for y in top..<(top + min(room, total) + 1) { for x in px0..<(px0 + pw) {
        let col: RGB = mix3((246, 240, 226), (236, 226, 204), Double(y - top) / Double(max(1, room)))
        c.sky(x, y, col); c.put(x, y, " ", 16)
    }}
    for (k, l) in lines.dropFirst(first).prefix(room).enumerated() {
        c.text(px0 + 4, top + k, l, k == 1 && first == 0 ? 137 : 237)
    }
    let foot = "written \(span(now - letter.written)) ago · opened \(longDate(letter.opened ?? now))"
    c.text(max(1, (w - foot.count) / 2), h - 2, foot, 180)
    if live {
        let keys = total > room ? "↑↓ scroll · q back" : "q back"
        c.text(w - keys.count - 2, h - 1, keys, 240)
    }
    return c
}

// ---------------------------------------------------------------- writing

private func compose() -> String? {
    let template = """


    # Write to the person you'll be. Lines starting with # are left out.
    # Save and close the editor to seal it. Leave it empty to change your mind.
    """
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("tegami-\(ProcessInfo.processInfo.processIdentifier).txt")
    try? template.write(to: file, atomically: true, encoding: .utf8)
    defer { try? FileManager.default.removeItem(at: file) }
    let env = ProcessInfo.processInfo.environment
    let p = Process()
    #if os(Windows)
    // Notepad unless you've set an editor. Newer Notepad may return before you've closed it, so wait for a nod.
    let editor = env["VISUAL"] ?? env["EDITOR"] ?? "notepad"
    p.executableURL = URL(fileURLWithPath: env["ComSpec"] ?? "C:\\Windows\\System32\\cmd.exe")
    p.arguments = ["/c", "\(editor) \"\(file.path)\""]
    guard (try? p.run()) != nil else { return nil }
    p.waitUntilExit()
    if (try? String(contentsOf: file, encoding: .utf8)) == template {
        print("Write your letter, save it, then press Enter here.", terminator: " ")
        _ = readLine()
    }
    #else
    let editor = env["VISUAL"] ?? env["EDITOR"]
        ?? (FileManager.default.isExecutableFile(atPath: "/usr/bin/nano") ? "nano" : "vi")
    p.executableURL = URL(fileURLWithPath: "/bin/sh")
    p.arguments = ["-c", "\(editor) \"$1\"", "sh", file.path]
    guard (try? p.run()) != nil else { return nil }
    p.waitUntilExit()
    #endif
    guard let raw = try? String(contentsOf: file, encoding: .utf8) else { return nil }
    return raw.components(separatedBy: "\n").filter { !$0.hasPrefix("#") }.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
}

@main struct Tegami {
    static let usage = """
    tegami: letters to your future self, sealed until their day.

      tegami                          The box of letters (enter opens one that's ready)
      tegami write                    Write a letter in your editor, then choose when it opens
      tegami write --open "in 1 year" Choose up front. Also: in 6 months, next spring, new year, 2027-06-01
      echo "…" | tegami write --open "next summer"
      tegami list                     When each letter opens
      tegami read N                   Read a letter you've already opened
      tegami --line                   One line: ✉ 3 sealed · next opens in 42 days
    """

    static func main() {
        Console.setup()
        var args = Array(CommandLine.arguments.dropFirst())
        if args.contains("--help") || args.contains("-h") { print(usage); return }
        func take(_ flag: String) -> String? {
            guard let i = args.firstIndex(of: flag) else { return nil }
            guard i + 1 < args.count else { fail("\(flag) needs a value") }
            let v = args[i + 1]; args.removeSubrange(i...i + 1); return v
        }
        let now = Date().timeIntervalSince1970

        switch args.first {
        case "write":
            args.removeFirst()
            let openArg = take("--open")
            guard args.isEmpty else { fail(usage) }
            var opens: Date?
            if let o = openArg { guard let d = When.parse(o) else { fail("I don't know when \"\(o)\" is. Try: in 1 year, in 6 months, next spring, 2027-06-01") }; opens = d }
            let text: String
            if Console.stdinIsTTY {
                guard let t = compose() else { fail("Couldn't open an editor. Set $EDITOR, or pipe the letter in: echo \"…\" | tegami write --open \"in 1 year\"") }
                text = t
            } else {
                text = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard !text.isEmpty else { print("Nothing written; nothing sealed."); return }
            while opens == nil {
                guard Console.stdinIsTTY else { fail("When should it open? Add --open \"in 1 year\"") }
                print("When should it open? (in 1 year, in 6 months, next spring, new year, 2027-06-01): ", terminator: "")
                guard let answer = readLine() else { fail("Not sealed.") }
                opens = When.parse(answer)
                if opens == nil { print("I didn't understand that one.") }
            }
            guard let opensAt = opens, opensAt.timeIntervalSince1970 > now else { fail("That's already passed. Pick a day still to come.") }
            do {
                let l = try Box.seal(text, opens: opensAt)
                print("✉ sealed in \(Wax.all[l.seal].name) wax. It opens on \(longDate(l.opens)), in \(span(l.opens - now)).")
            } catch { fail("Couldn't keep the letter: \(error.localizedDescription)") }
            return
        case "list":
            let all = Box.all()
            if all.isEmpty { print("The box is empty. Write one: tegami write"); return }
            for (i, l) in all.enumerated() {
                let state = l.opened != nil ? "opened \(longDate(l.opened!)) · tegami read \(i + 1)" : l.due(now) ? "ready to open" : "opens \(longDate(l.opens)) (in \(span(l.opens - now)))"
                print("\(i + 1)  written \(longDate(l.written))  ·  \(state)")
            }
            return
        case "read":
            let all = Box.all()
            guard args.count == 2, let n = Int(args[1]), n >= 1, n <= all.count else { fail("Use tegami read N (see tegami list).") }
            let l = all[n - 1]
            guard l.opened != nil else { fail(l.due(now) ? "That one's ready. Open it properly: run tegami and press enter." : "Not yet. It opens in \(span(l.opens - now)).") }
            print("\(longDate(l.written))\n\n\(l.text)")
            return
        default: break
        }
        let line = args.contains("--line"), once = args.contains("--once")
        let frameAt = take("--opening").flatMap(Double.init), readFrame = take("--reading").flatMap(Int.init)
        args.removeAll { $0 == "--line" || $0 == "--once" }
        guard args.isEmpty else { fail(usage) }
        var letters = Box.all()
        if line {
            let sealed = letters.filter { $0.opened == nil }, ready = sealed.filter { $0.due(now) }
            if !ready.isEmpty { print("✉ a letter from \(span(now - ready[0].written)) ago is ready to open: tegami"); return }
            if let next = sealed.first { print("✉ \(sealed.count) sealed · next opens in \(span(next.opens - now))") } else { print("✉ no letters") }
            return
        }
        let env = ProcessInfo.processInfo.environment
        let tty = Console.stdoutIsTTY
        let color = env["NO_COLOR"] == nil && (tty || env["FORCE_COLOR"] != nil)
        if once || frameAt != nil || readFrame != nil || !tty || !Console.stdinIsTTY {
            var (w, h) = tty ? terminalSize() : (100, 30)
            if let c = env["COLUMNS"].flatMap(Int.init), let l = env["LINES"].flatMap(Int.init) { (w, h) = (c, l) }
            let first = letters.first { $0.opened == nil } ?? letters.first
            if let t = frameAt, let l = first { print(opening(w: w, h: h - 1, letter: l, t: t).render(color: color)); return }
            if let n = readFrame, let l = first { print(reading(w: w, h: h - 1, letter: l, shown: n, scroll: 0, now: now, live: false).render(color: color)); return }
            print(home(w: w, h: h - 1, letters: letters, chosen: -1, now: now, t: 0.8, live: false, note: nil).render(color: color))
            return
        }

        Console.onQuit { _ in quitFlag = 1 }
        let terminal = Terminal()
        terminal.open()
        defer { terminal.close() }
        enum Mode { case box, opening(Letter, Double), reading(Letter, Double, Int) }
        var mode = Mode.box, size = (0, 0), note: String?, noteUntil = 0.0
        var chosen = letters.firstIndex { $0.opened == nil && $0.due(now) } ?? 0
        let began = Date().timeIntervalSince1970
        while quitFlag == 0 {
            let t = Date().timeIntervalSince1970
            let sealed = letters.filter { $0.opened == nil }
            for key in terminal.keys() {
                switch mode {
                case .box:
                    switch key {
                    case 113, 81, 3: quitFlag = 1
                    case 60, 104: chosen = max(0, chosen - 1)
                    case 62, 108: chosen = min(max(0, min(sealed.count, 5) - 1), chosen + 1)
                    case 13, 10, 32, 111:
                        guard chosen < sealed.count else { break }
                        let l = sealed[chosen]
                        if l.due(t) { mode = .opening(l, t) } else { note = "not yet · it opens on \(longDate(l.opens)), in \(span(l.opens - t))"; noteUntil = t + 3 }
                    default: break
                    }
                case .opening(let l, let start):
                    if t - start > 0.5 { mode = .reading(l, start + 3.2 - 60, 0) } // any key skips ahead
                    if key == 113 || key == 3 { quitFlag = 1 }
                case .reading(let l, let start, let scroll):
                    switch key {
                    case 113, 81, 27, 3: letters = Box.all(); mode = .box; chosen = min(chosen, max(0, letters.filter { $0.opened == nil }.count - 1))
                    case 106, 66, 62: mode = .reading(l, start - 1000, scroll + 1)
                    case 107, 65, 60: mode = .reading(l, start - 1000, max(0, scroll - 1))
                    default: mode = .reading(l, start - 1000, scroll) // show it all at once
                    }
                }
            }
            if case .opening(var l, let start) = mode, t - start > 3.2 { // the letter is out: it's been opened
                l.opened = t
                try? Box.save(l)
                mode = .reading(l, start + 3.2, 0)
            }
            if t > noteUntil { note = nil }
            let s = terminalSize()
            let clear = s != size ? "\u{1b}[2J" : ""
            size = s
            let frame: Canvas
            switch mode {
            case .box: frame = home(w: s.0, h: s.1, letters: letters, chosen: chosen, now: t, t: t - began, live: true, note: note)
            case .opening(let l, let start): frame = opening(w: s.0, h: s.1, letter: l, t: t - start)
            case .reading(let l, let start, let scroll): frame = reading(w: s.0, h: s.1, letter: l, shown: Int((t - start) * 45), scroll: scroll, now: t, live: true)
            }
            write(clear + "\u{1b}[H" + frame.render(color: color))
            Console.sleep(50_000)
        }
    }

    static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("tegami: \(message)\n".utf8))
        exit(1)
    }
}
