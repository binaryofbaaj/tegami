import Foundation

// A letter, sealed until its day. The body is kept base64-encoded: not secret (this isn't encryption),
// just not readable at a glance, so you can't spoil it for yourself by accident.
struct Letter: Codable {
    var id: String
    var written: Double
    var opens: Double
    var body: String           // base64
    var seal: Int              // which wax colour
    var opened: Double?

    var text: String { Data(base64Encoded: body).map { String(decoding: $0, as: UTF8.self) } ?? "" }
    func due(_ now: Double) -> Bool { opens <= now }
}

enum Box {
    private static var home: String { ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory() }
    static var folder: URL { URL(fileURLWithPath: home).appendingPathComponent(".local/state/tegami") }

    static func all() -> [Letter] {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: folder.path) else { return [] }
        return names.filter { $0.hasSuffix(".json") }.compactMap {
            try? JSONDecoder().decode(Letter.self, from: Data(contentsOf: folder.appendingPathComponent($0)))
        }.sorted { ($0.opens, $0.written) < ($1.opens, $1.written) }
    }

    static func save(_ l: Letter) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(l).write(to: folder.appendingPathComponent(l.id + ".json"), options: .atomic)
    }

    static func remove(_ l: Letter) { try? FileManager.default.removeItem(at: folder.appendingPathComponent(l.id + ".json")) }

    static func seal(_ text: String, opens: Date, now: Date = Date()) throws -> Letter {
        let f = DateFormatter(); f.dateFormat = "yyyyMMdd-HHmmss"
        let l = Letter(id: f.string(from: now) + "-" + String(Int.random(in: 1000...9999)), written: now.timeIntervalSince1970,
                       opens: opens.timeIntervalSince1970, body: Data(text.utf8).base64EncodedString(), seal: Int.random(in: 0..<Wax.all.count))
        try save(l)
        return l
    }
}

enum Wax {
    static let all: [(name: String, rgb: (Double, Double, Double))] = [
        ("vermilion", (176, 38, 30)), ("pine", (40, 96, 64)), ("indigo", (40, 56, 112)),
        ("plum", (110, 40, 82)), ("gold", (184, 140, 52)), ("ink", (40, 38, 44)),
    ]
}

// ---------------------------------------------------------------- when should it open?

enum When {
    // "in 1 year", "in 6 months", "in 3 weeks", "in 10 days", "tomorrow", "next week/month/year",
    // "next spring/summer/autumn/fall/winter", "new year", or a date: 2027-06-01
    static func parse(_ raw: String, from now: Date = Date()) -> Date? {
        let s = raw.lowercased().trimmingCharacters(in: .whitespaces)
        let cal = Calendar.current
        let morning = { (d: Date) -> Date in cal.date(bySettingHour: 8, minute: 0, second: 0, of: d) ?? d }
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.isLenient = false
        if let d = f.date(from: s) { return morning(d) }
        if s == "tomorrow" { return morning(cal.date(byAdding: .day, value: 1, to: now)!) }
        let words = s.split(separator: " ").map(String.init)
        let units: [String: Calendar.Component] = ["minute": .minute, "hour": .hour, "day": .day, "week": .weekOfYear, "month": .month, "year": .year]
        func unit(_ w: String) -> Calendar.Component? { units[w.hasSuffix("s") ? String(w.dropLast()) : w] }
        let numbers = ["a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "twelve": 12]
        if words.count == 3, words[0] == "in", let n = Int(words[1]) ?? numbers[words[1]], let u = unit(words[2]), n > 0 {
            let d = cal.date(byAdding: u, value: n, to: now)!
            return u == .minute || u == .hour ? d : morning(d)
        }
        if words.count == 2, words[0] == "next" {
            if let u = unit(words[1]) { return morning(cal.date(byAdding: u, value: 1, to: now)!) }
            let seasons = ["spring": (3, 20), "summer": (6, 21), "autumn": (9, 22), "fall": (9, 22), "winter": (12, 21)]
            if let (m, d) = seasons[words[1]] {
                var c = cal.dateComponents([.year], from: now); c.month = m; c.day = d; c.hour = 8
                var date = cal.date(from: c)!
                if date <= now { c.year! += 1; date = cal.date(from: c)! }
                return date
            }
        }
        if s == "new year" || s == "new year's day" {
            var c = cal.dateComponents([.year], from: now); c.year! += 1; c.month = 1; c.day = 1; c.hour = 8
            return cal.date(from: c)
        }
        return nil
    }
}

// ---------------------------------------------------------------- words for spans of time

func span(_ seconds: Double) -> String {
    let d = Int((abs(seconds) / 86400).rounded(.down))
    if abs(seconds) < 3600 { return "\(max(1, Int(abs(seconds) / 60))) min" }
    if abs(seconds) < 86400 { let h = Int(abs(seconds) / 3600); return "\(h) hour\(h == 1 ? "" : "s")" }
    if d < 60 { return "\(d) day\(d == 1 ? "" : "s")" }
    if d >= 355 && d < 380 { return "1 year" }
    if d < 730 { let m = Int((Double(d) / 30.44).rounded()); return "\(m) month\(m == 1 ? "" : "s")" }
    let y = Double(d) / 365.25
    return y.truncatingRemainder(dividingBy: 1) < 0.15 ? "\(Int(y)) years" : String(format: "%.1f years", y)
}

func longDate(_ t: Double) -> String {
    let f = DateFormatter(); f.dateFormat = "d MMMM yyyy"; f.locale = Locale(identifier: "en_GB")
    return f.string(from: Date(timeIntervalSince1970: t))
}

func seedOf(_ s: String) -> Int { s.utf8.reduce(5381) { ($0 &* 33 &+ Int($1)) & 0xFFFFF } }
