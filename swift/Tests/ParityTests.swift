import Foundation
import XCTest

@testable import ArabicMatch

/// كل استدعاء في اختبارات جافاسكربت انسجل مع نتيجته في dart/test/vectors.json،
/// وهنا نتأكد إن نسخة Swift تطلع نفس النتيجة بالضبط.
final class ParityTests: XCTestCase {
    typealias Object = [String: Any]

    func flag(_ o: Object, _ key: String, _ fallback: Bool) -> Bool { o[key] as? Bool ?? fallback }

    func norm(_ o: Object) -> NormalizeOptions {
        var n = NormalizeOptions()
        n.diacritics = flag(o, "diacritics", true)
        n.tatweel = flag(o, "tatweel", true)
        n.alef = flag(o, "alef", true)
        n.taMarbuta = flag(o, "taMarbuta", true)
        n.alefMaqsura = flag(o, "alefMaqsura", true)
        n.hamza = flag(o, "hamza", true)
        n.persian = flag(o, "persian", true)
        n.digits = flag(o, "digits", true)
        n.punctuation = flag(o, "punctuation", true)
        n.lowercase = flag(o, "lowercase", true)
        n.spaces = flag(o, "spaces", true)
        n.article = o["article"] as? Bool
        n.keepAl = o["keepAl"] as? [String] ?? []
        return n
    }

    func options(_ o: Object) -> MatchOptions {
        var m = MatchOptions()
        m.names = flag(o, "names", false)
        m.keyboard = flag(o, "keyboard", true)
        m.prefixes = o["prefixes"] as? Bool
        m.conjunctions = flag(o, "conjunctions", false)
        m.allowTies = flag(o, "allowTies", false)
        m.ignoreAlone = o["ignoreAlone"] as? [String] ?? []
        m.normalize = norm(o["normalizeOptions"] as? Object ?? [:])
        if let t = (o["tolerance"] as? NSNumber)?.doubleValue { m.tolerance = { _ in t } }
        return m
    }

    struct Item {
        var value: String
        var aliases: [String]
    }

    func items(_ v: Any) -> [Item] {
        (v as! [Any]).map {
            if let o = $0 as? Object { return Item(value: o["value"] as! String, aliases: o["aliases"] as? [String] ?? []) }
            return Item(value: $0 as! String, aliases: [])
        }
    }

    func number(_ d: Double) -> String { d == .infinity ? "Infinity" : String((d * 1e12).rounded() / 1e12) }

    func show(_ m: Match<Item>) -> String {
        "{\(m.value)|\(m.index)|\(number(m.score))|\(m.via == .text ? "" : m.via.rawValue)}"
    }

    func call(_ fn: String, _ args: [Any]) -> String {
        func text(_ i: Int) -> String {
            guard i < args.count else { return "" }
            if let s = args[i] as? String { return s }
            return args[i] is NSNull ? "" : "\(args[i])"
        }
        func object(_ i: Int) -> Object { i < args.count ? args[i] as? Object ?? [:] : [:] }
        let a = text(0)
        switch fn {
        case "normalize": return Arabic.normalize(a, options: norm(object(1)))
        case "removeDiacritics": return Arabic.removeDiacritics(a)
        case "removeTatweel": return Arabic.removeTatweel(a)
        case "normalizeDigits": return Arabic.normalizeDigits(a)
        case "toArabicDigits":
            return Arabic.toArabicDigits(
                a, persian: flag(object(1), "persian", false), separators: flag(object(1), "separators", false))
        case "isArabic": return "\(Arabic.isArabic(a))"
        case "fixKeyboard":
            let to: [String: KeyboardLanguage] = ["ar": .arabic, "en": .english]
            return Arabic.fixKeyboard(a, to: to[object(1)["to"] as? String ?? ""])
        case "areConfusable": return "\(Arabic.areConfusable(a.unicodeScalars.first!, text(1).unicodeScalars.first!))"
        case "distance":
            let o = object(2)
            let mode: DistanceMode = flag(o, "names", false) ? .names : flag(o, "confusable", false) ? .confusable : .plain
            return number(Arabic.distance(a, text(1), mode: mode))
        case "similarity": return number(Arabic.similarity(a, text(1), options: norm(object(2))))
        case "translitDistance": return number(Arabic.translitDistance(a, text(1)))
        case "isSameName":
            return "\(Arabic.isSameName(a, text(1), threshold: (object(2)["threshold"] as? NSNumber)?.doubleValue ?? 0.6))"
        case "isMatch": return "\(Arabic.isMatch(a, text(1), options: options(object(2))))"
        case "findBest":
            return Arabic.findBest(a, in: items(args[1]), by: \.value, aliases: \.aliases, options: options(object(2)))
                .map(show) ?? "null"
        case "search":
            let limit = (object(2)["limit"] as? NSNumber)?.intValue ?? .max
            return Arabic.search(a, in: items(args[1]), by: \.value, aliases: \.aliases, options: options(object(2)))
                .prefix(limit).map(show).joined(separator: ",")
        case "highlight":
            return Arabic.highlight(a, text(1), fuzzy: flag(object(2), "fuzzy", true), options: options(object(2)))
                .map { "{\($0.text)|\($0.isMatch)}" }.joined(separator: ",")
        case "highlightHTML":
            return Arabic.highlightHTML(
                a, text(1), tag: object(2)["tag"] as? String ?? "mark", fuzzy: flag(object(2), "fuzzy", true),
                options: options(object(2)))
        default: fatalError(fn)
        }
    }

    func expected(_ fn: String, _ v: Any) -> String {
        switch v {
        case let list as [Any]: return list.map { expected(fn, $0) }.joined(separator: ",")
        case let o as Object:
            if let text = o["text"] as? String { return "{\(text)|\(o["match"] as! Bool)}" }
            let score = (o["score"] as! NSNumber).doubleValue
            return "{\(o["value"] as! String)|\((o["index"] as! NSNumber).intValue)|\(number(score))|\(o["via"] as? String ?? "")}"
        case let s as String: return s
        case is NSNull: return "null"
        case let n as NSNumber:
            return ["distance", "similarity", "translitDistance"].contains(fn) ? number(n.doubleValue) : "\(n.boolValue)"
        default: fatalError("\(v)")
        }
    }

    func testSameResultsAsJavaScript() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let file =
            ProcessInfo.processInfo.environment["VECTORS"].map { URL(fileURLWithPath: $0) }
            ?? root.appendingPathComponent("../../dart/test/vectors.json")
        let vectors = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as! [[Any]]
        XCTAssertGreaterThan(vectors.count, 2000)
        var bad = 0
        for v in vectors {
            let fn = v[0] as! String
            let got = call(fn, v[1] as! [Any]).scalars
            let want = expected(fn, v[2]).scalars
            if got != want {
                bad += 1
                if bad <= 5 { print("\(fn)\(v[1])\n want \(String(want))\n  got \(String(got))") }
            }
        }
        print("\(vectors.count) cases, \(bad) different")
        XCTAssertEqual(bad, 0)
    }
}
