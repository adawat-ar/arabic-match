// كل استدعاء في اختبارات جافاسكربت انسجل مع نتيجته في dart/test/vectors.json،
// وهنا نتأكد إن نسخة C# تطلع نفس النتيجة بالضبط، وإن أمثلة README صحيحة.
// التشغيل: dotnet run --project csharp/tests -- dart/test/vectors.json
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;
using ArabicMatch;

var json = new JsonSerializerOptions { Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };
var bad = 0;

void Fail(string message)
{
    if (bad++ < 5) Console.WriteLine(message);
}

var vectors = JsonNode.Parse(File.ReadAllText(args[0]))!.AsArray();
foreach (var v in vectors)
{
    var fn = (string)v![0]!;
    var a = v[1]!.AsArray();
    string got;
    try { got = Vectors.Plain(Vectors.Call(fn, a)); }
    catch (Exception e) { got = e.ToString(); }
    var want = Vectors.Plain(v[2]);
    if (got != want) Fail($"{fn}{a.ToJsonString(json)}\n  JS: {want}\n  C#: {got}");
}

void Example(object? got, object? want, string name)
{
    if (!Equals(got, want)) Fail($"{name}: {got} ≠ {want}");
}

var names = new MatchOptions { Names = true };
Example(Arabic.Normalize("قَالَ مُصْطَفَى: المـــدرسة ٢٠٢٦"), "قال مصطفي المدرسه 2026", "Normalize");
Example(Arabic.IsMatch("مدرسه", "مدرسة"), true, "مدرسه");
Example(Arabic.IsMatch("برشلونا", "برشلونة"), true, "برشلونا");
Example(Arabic.IsMatch("قطر", "قطن"), false, "قطر");
Example(Arabic.IsMatch("ظابط", "ضابط"), true, "ظابط");
Example(Arabic.IsMatch("hgvdhq", "الرياض"), true, "hgvdhq");
Example(Arabic.FixKeyboard("hgvdhq"), "الرياض", "FixKeyboard");
Example(Arabic.IsMatch("عبدالرحمن", "عبد الرحمن", names), true, "عبدالرحمن");
Example(Arabic.IsMatch("محمد", "محمود", names), false, "محمود");
Example(Arabic.IsMatch("Mo7amed", "محمد", names), true, "Mo7amed");
Example(Arabic.IsMatch("Hassan", "حسين", names), false, "Hassan");
Example(Arabic.HighlightHtml("ذهبت إلى الرياض", "الرياض"), "ذهبت إلى <mark>الرياض</mark>", "HighlightHtml");
Example(Arabic.HighlightHtml("🎉 وصلت الرياض", "الرياض"), "🎉 وصلت <mark>الرياض</mark>", "emoji");
var employees = new[] { (Id: 7, Name: "عبد الله الشمري"), (Id: 9, Name: "فاطمة الزهراني") };
Example(Arabic.FindBest("عبدالله الشمرى", employees, e => e.Name, options: names)?.Item.Id, 7, "FindBest<T>");
Example(Arabic.Normalize(null) + Arabic.FindBest(null, new[] { "أ" }) + Arabic.IsMatch(null, null), "False", "null");

Console.WriteLine($"{vectors.Count} حالة، أخطاء: {bad}");
return bad > 0 || vectors.Count < 2000 ? 1 : 0;

static class Vectors
{
    static readonly JsonSerializerOptions Json = new() { Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };

    static bool? Bool(JsonNode? o, string key) => (bool?)o?[key];

    static string[] List(JsonNode? o, string key) => o?[key]?.AsArray().Select(x => (string)x!).ToArray() ?? [];

    static NormalizeOptions Norm(JsonNode? o) => new()
    {
        Diacritics = Bool(o, "diacritics") ?? true, Tatweel = Bool(o, "tatweel") ?? true, Alef = Bool(o, "alef") ?? true,
        TaMarbuta = Bool(o, "taMarbuta") ?? true, AlefMaqsura = Bool(o, "alefMaqsura") ?? true, Hamza = Bool(o, "hamza") ?? true,
        Persian = Bool(o, "persian") ?? true, Digits = Bool(o, "digits") ?? true, Punctuation = Bool(o, "punctuation") ?? true,
        Lowercase = Bool(o, "lowercase") ?? true, Spaces = Bool(o, "spaces") ?? true, Article = Bool(o, "article"), KeepAl = List(o, "keepAl"),
    };

    static MatchOptions Options(JsonNode? o)
    {
        var m = new MatchOptions
        {
            Names = Bool(o, "names") ?? false, Keyboard = Bool(o, "keyboard") ?? true, Prefixes = Bool(o, "prefixes"),
            Conjunctions = Bool(o, "conjunctions") ?? false, AllowTies = Bool(o, "allowTies") ?? false,
            IgnoreAlone = List(o, "ignoreAlone"), Normalize = Norm(o?["normalizeOptions"]),
        };
        if (o?["tolerance"] is { } t) { var n = (double)t; m.Tolerance = _ => n; }
        return m;
    }

    static string Value(JsonNode? c) => c is JsonObject ? (string)c["value"]! : (string)c!;

    static IEnumerable<string>? Aliases(JsonNode? c) => c is JsonObject ? List(c, "aliases") : null;

    static JsonNode Result<T>(Match<T> m) => new JsonObject
    {
        ["value"] = m.Value, ["index"] = m.Index, ["score"] = m.Score,
        ["via"] = m.Via == MatchVia.Text ? null : m.Via.ToString().ToLowerInvariant(),
    };

    static JsonNode Number(double d) => double.IsPositiveInfinity(d) ? "Infinity" : d;

    static string? Str(JsonNode? n) => n is null ? null : n.GetValueKind() == JsonValueKind.String ? (string)n! : n.ToJsonString();

    public static JsonNode? Call(string fn, JsonArray a)
    {
        var x = Str(a[0]);
        var o1 = a.Count > 1 ? a[1] : null;
        var o2 = a.Count > 2 ? a[2] : null;
        switch (fn)
        {
            case "normalize": return Arabic.Normalize(x, Norm(o1));
            case "removeDiacritics": return Arabic.RemoveDiacritics(x);
            case "removeTatweel": return Arabic.RemoveTatweel(x);
            case "normalizeDigits": return Arabic.NormalizeDigits(x);
            case "toArabicDigits": return Arabic.ToArabicDigits(x, Bool(o1, "persian") ?? false, Bool(o1, "separators") ?? false);
            case "isArabic": return Arabic.IsArabic(x);
            case "fixKeyboard":
                return Arabic.FixKeyboard(x, (string?)o1?["to"] switch { "ar" => KeyboardLanguage.Arabic, "en" => KeyboardLanguage.English, _ => KeyboardLanguage.Auto });
            case "areConfusable": return Arabic.AreConfusable(x![0], Str(o1)![0]);
            case "distance": return Number(Arabic.Distance(x, Str(o1), Bool(o2, "confusable") ?? false, Bool(o2, "names") ?? false));
            case "similarity": return Number(Arabic.Similarity(x, Str(o1), Norm(o2)));
            case "translitDistance": return Number(Arabic.TranslitDistance(x, Str(o1)));
            case "isSameName": return Arabic.IsSameName(x, Str(o1), (double?)o2?["threshold"] ?? 0.6);
            case "isMatch": return Arabic.IsMatch(x, Str(o1), Options(o2));
            case "findBest": return Arabic.FindBest(x, o1!.AsArray(), Value, Aliases, Options(o2)) is { } m ? Result(m) : null;
            case "search":
                return new JsonArray(Arabic.Search(x, o1!.AsArray(), Value, Aliases, Options(o2)).Take((int?)o2?["limit"] ?? int.MaxValue).Select(Result).ToArray());
            case "highlight":
                return new JsonArray(Arabic.Highlight(x, Str(o1), Bool(o2, "fuzzy") ?? true, Options(o2))
                    .Select(p => (JsonNode)new JsonObject { ["text"] = p.Text, ["match"] = p.IsMatch }).ToArray());
            case "highlightHTML":
                return Arabic.HighlightHtml(x, Str(o1), (string?)o2?["tag"] ?? "mark", Bool(o2, "fuzzy") ?? true, Options(o2));
        }
        throw new NotSupportedException(fn);
    }

    // نقارن الحقول المشتركة بس، والأرقام بنفس الشكل
    public static string Plain(JsonNode? n) => n switch
    {
        null => "null",
        JsonArray l => "[" + string.Join(",", l.Select(Plain)) + "]",
        JsonObject o => "{" + string.Join(",", new[] { "value", "index", "score", "via", "text", "match" }.Where(o.ContainsKey).Select(k => k + ":" + Plain(o[k]))) + "}",
        _ when n.GetValueKind() == JsonValueKind.Number => Math.Round(double.Parse(n.ToJsonString(), System.Globalization.CultureInfo.InvariantCulture), 12).ToString("R", System.Globalization.CultureInfo.InvariantCulture),
        _ => n.ToJsonString(Json),
    };
}
