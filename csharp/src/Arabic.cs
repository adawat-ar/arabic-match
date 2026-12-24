using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;

namespace ArabicMatch;

/// <summary>
/// تطبيع النص العربي ومطابقته بتسامح مع الأخطاء الإملائية.
/// نسخة C# من arabic-match، وتطلع نفس نتائج نسخة جافاسكربت (src/index.js).
/// </summary>
public static class Arabic
{
    private static readonly NormalizeOptions DefaultNormalize = new();
    private static readonly NormalizeOptions CharNormalize = new() { Punctuation = false, Spaces = false };

    /// <summary>يطبّع النص العربي عشان تصير الكتابات المختلفة لنفس الكلمة متساوية: أحمَد = احمد.</summary>
    public static string Normalize(string? text, NormalizeOptions? options = null)
    {
        options ??= DefaultNormalize;
        return NormalizeCore(text, options, options.Article ?? false);
    }

    internal static string NormalizeCore(string? text, NormalizeOptions o, bool article)
    {
        var s = text ?? "";
        if (o.Diacritics || o.Tatweel) s = Remove(s, o.Diacritics, o.Tatweel);
        if (article) s = StripArticle(s, o.KeepAl);
        var sb = new StringBuilder(s.Length);
        foreach (var raw in s)
        {
            var c = raw;
            if (o.Alef && Letters.IsAlef(c)) c = 'ا';
            else if (o.TaMarbuta && c == 'ة') c = 'ه';
            else if (o.AlefMaqsura && c == 'ى') c = 'ي';
            else if (o.Hamza && c == 'ؤ') c = 'و';
            else if (o.Hamza && c == 'ئ') c = 'ي';
            else if (o.Persian && c is '\u06A9' or '\u06AF') c = 'ك';
            else if (o.Persian && c is '\u06CC' or '\u06CD' or '\u06D0') c = 'ي';
            sb.Append(c);
        }
        s = sb.ToString();
        if (o.Digits) s = Letters.WesternDigits(s);
        if (o.Lowercase) s = s.Replace("\u0130", "i\u0307").ToLowerInvariant();
        if (o.Punctuation || o.Spaces) s = Clean(s, o.Punctuation, o.Spaces);
        return s;
    }

    /// <summary>يشيل التشكيل فقط: مُحَمَّد ← محمد.</summary>
    public static string RemoveDiacritics(string? text) => Remove(text ?? "", true, false);

    /// <summary>يشيل التطويل فقط: مـــرحبا ← مرحبا.</summary>
    public static string RemoveTatweel(string? text) => Remove(text ?? "", false, true);

    /// <summary>يحوّل الأرقام العربية والفارسية للأرقام الغربية: ٢٠٢٦ ← 2026.</summary>
    public static string NormalizeDigits(string? text) =>
        BetweenDigits(Letters.WesternDigits(text ?? ""), '0', ('٫', '.'), ('٬', ','));

    /// <summary>يحوّل الأرقام الغربية للأرقام العربية: 2026 ← ٢٠٢٦.</summary>
    /// <param name="text">النص.</param>
    /// <param name="persian">الأرقام الفارسية (۲۰۲۶).</param>
    /// <param name="separators">يحوّل الفاصلة العشرية ٣٫٥ وفاصل الآلاف ١٬٠٠٠ بين الأرقام.</param>
    public static string ToArabicDigits(string? text, bool persian = false, bool separators = false)
    {
        var digits = persian ? Letters.PersianDigits : Letters.ArabicDigits;
        var sb = new StringBuilder(text ?? "");
        for (var i = 0; i < sb.Length; i++)
        {
            if (sb[i] is >= '0' and <= '9') sb[i] = digits[sb[i] - '0'];
        }
        var s = sb.ToString();
        return separators ? BetweenDigits(s, digits[0], ('.', '٫'), (',', '٬')) : s;
    }

    /// <summary>هل النص يحتوي حروف عربية؟</summary>
    public static bool IsArabic(string? text) =>
        (text ?? "").Any(c => c is (>= '\u0600' and <= '\u06FF') or (>= '\u0750' and <= '\u077F') or (>= '\u08A0' and <= '\u08FF'));

    /// <summary>يصلّح النص اللي انكتب واللغة غلط في الكيبورد: hgvdhq ← الرياض.</summary>
    public static string FixKeyboard(string? text, KeyboardLanguage to = KeyboardLanguage.Auto)
    {
        var s = text ?? "";
        if (to == KeyboardLanguage.Auto)
        {
            to = Letters.HasArabic(s) && !Letters.HasLatin(s) ? KeyboardLanguage.English : KeyboardLanguage.Arabic;
        }
        var sb = new StringBuilder(s.Length);
        for (var i = 0; i < s.Length; i++)
        {
            if (to == KeyboardLanguage.Arabic)
            {
                if (Letters.EnglishToArabic.TryGetValue(s[i], out var ar) || Letters.EnglishToArabic.TryGetValue(char.ToLowerInvariant(s[i]), out ar)) sb.Append(ar);
                else sb.Append(s[i]);
            }
            else if (i + 1 < s.Length && Letters.ArabicToEnglish.TryGetValue(s.Substring(i, 2), out var en))   // لا ، لأ ...
            {
                sb.Append(en);
                i++;
            }
            else sb.Append(Letters.ArabicToEnglish.TryGetValue(s[i].ToString(), out en) ? en : s[i]);
        }
        return sb.ToString();
    }

    /// <summary>هل الحرفين من الحروف اللي تتلخبط؟ مثل ض و ظ.</summary>
    public static bool AreConfusable(char a, char b) => Letters.AreConfusable(a, b);

    /// <summary>مسافة ليفنشتاين: عدد التعديلات (إضافة/حذف/تبديل حرف) بين نصين.</summary>
    /// <param name="a">النص الأول.</param>
    /// <param name="b">النص الثاني.</param>
    /// <param name="confusable">الحرف الشبيه، ونسيان الهمزة "ء"، وتكرار الحرف (جددة) = نص خطأ، وتبديل مكان حرفين جنب بعض (الرايض) = خطأ واحد.</param>
    /// <param name="names">أي حرف زايد أو ناقص أو مختلف (غير الشبيه والهمزة) = 10، يعني اسم ثاني.</param>
    public static double Distance(string? a, string? b, bool confusable = false, bool names = false) =>
        EditDistance(a ?? "", b ?? "", names, names || confusable, double.PositiveInfinity);

    /// <param name="a">النص الأول.</param>
    /// <param name="b">النص الثاني.</param>
    /// <param name="names">وضع الأسماء.</param>
    /// <param name="weighted">نحسب الحرف الشبيه والهمزة نص خطأ.</param>
    /// <param name="limit">إذا المسافة أكيد بتتعدّاه نوقف بدري ونرجّع ما لا نهاية.</param>
    internal static double EditDistance(string a, string b, bool names, bool weighted, double limit)
    {
        var x = Letters.CodePoints(a);
        var y = Letters.CodePoints(b);
        double hard = names ? 10 : 1;
        var typing = weighted && !names;   // أخطاء الكتابة السريعة: حرف مكرر، أو حرفين متبادلين. الأسماء ما نتساهل فيها
        // تكلفة زيادة أو نقص الحرف: الهمزة ناس كثير ما يكتبونها (سما = سماء)
        double Cost(int[] s, int i) => (weighted && s[i] == 'ء') || (typing && i > 0 && s[i] == s[i - 1]) ? 0.5 : hard;

        var before = new double[y.Length + 1];
        var prev = new double[y.Length + 1];
        var cur = new double[y.Length + 1];
        for (var j = 0; j < y.Length; j++) prev[j + 1] = prev[j] + Cost(y, j);
        double low = 0;
        for (var i = 0; i < x.Length; i++)
        {
            var w = Cost(x, i);
            cur[0] = prev[0] + w;
            var min = cur[0];
            for (var j = 0; j < y.Length; j++)
            {
                var d = prev[j] + (x[i] == y[j] ? 0 : weighted && Letters.AreConfusable(x[i], y[j]) ? 0.5 : hard);
                d = Math.Min(d, Math.Min(prev[j + 1] + w, cur[j] + Cost(y, j)));
                if (typing && i > 0 && j > 0 && x[i] != y[j] && x[i] == y[j - 1] && y[j] == x[i - 1]) d = Math.Min(d, before[j - 1] + 1);
                cur[j + 1] = d;
                if (d < min) min = d;
            }
            if (min > limit && low > limit) return double.PositiveInfinity;
            low = min;
            (before, prev, cur) = (prev, cur, before);
        }
        return prev[y.Length];
    }

    /// <summary>نسبة التشابه بين نصين بعد التطبيع، من 0 إلى 1.</summary>
    public static double Similarity(string? a, string? b, NormalizeOptions? options = null)
    {
        options ??= DefaultNormalize;
        var x = NormalizeCore(a, options, options.Article ?? true).Replace(" ", "");
        var y = NormalizeCore(b, options, options.Article ?? true).Replace(" ", "");
        var length = Math.Max(Letters.CodePoints(x).Length, Letters.CodePoints(y).Length);
        return length == 0 ? 1 : 1 - Distance(x, y, confusable: true) / length;
    }

    /// <summary>كم يبعد اسم مكتوب بحروف لاتينية عن اسم مكتوب بالعربي (0 = نفس الاسم).</summary>
    public static double TranslitDistance(string? latin, string? arabic) => Transliteration.Distance(latin ?? "", arabic ?? "");

    /// <summary>هل الاسم اللاتيني هو نفس الاسم العربي؟ Mohammed = محمد.</summary>
    public static bool IsSameName(string? latin, string? arabic, double threshold = 0.6) => TranslitDistance(latin, arabic) <= threshold;

    /// <summary>كم خطأ إملائي نسمح فيه حسب طول الكلمة.</summary>
    public static double DefaultTolerance(int length) => length <= 3 ? 0 : length <= 6 ? 1 : 2;

    /// <summary>هل النصين نفس الشي مع التسامح في الإملاء؟</summary>
    public static bool IsMatch(string? a, string? b, MatchOptions? options = null) => FindBest(a, new[] { b ?? "" }, options) != null;

    /// <summary>يدوّر على أقرب عنصر للإجابة من قائمة، أو null.</summary>
    public static Match<string>? FindBest(string? query, IEnumerable<string> candidates, MatchOptions? options = null) =>
        FindBest(query, candidates, static s => s, null, options);

    /// <summary>يدوّر على أقرب عنصر للإجابة من قائمة كائنات، أو null.</summary>
    /// <param name="query">الإجابة.</param>
    /// <param name="candidates">القائمة.</param>
    /// <param name="value">النص اللي نقارن فيه، مثل <c>c =&gt; c.Name</c>.</param>
    /// <param name="aliases">أسماء بديلة للعنصر.</param>
    /// <param name="options">الخيارات.</param>
    public static Match<T>? FindBest<T>(
        string? query, IEnumerable<T> candidates, Func<T, string> value, Func<T, IEnumerable<string>?>? aliases = null, MatchOptions? options = null)
    {
        if (candidates is null) throw new ArgumentNullException(nameof(candidates));
        if (value is null) throw new ArgumentNullException(nameof(value));
        options ??= new MatchOptions();
        var matcher = new Matcher(query, options);
        if (matcher.Base.Length < 2 || (matcher.Base.Length == 2 && Letters.Size(matcher.Base, 0) == 2)) return null;
        var generic = options.IgnoreAlone.Any(w => matcher.Norm(w) == matcher.Base);
        var found = new List<(double Rank, Match<T> Match)>();
        var index = -1;
        foreach (var item in candidates)
        {
            index++;
            var text = value(item) ?? "";
            var r = matcher.Score(Names(item, text, aliases), false);
            if (!double.IsPositiveInfinity(r.Score)) found.Add((r.Rank, new Match<T>(text, item, index, r.Score, r.Via)));
        }
        if (found.Count == 0) return null;
        var top = found[0];
        foreach (var f in found)
        {
            if (f.Rank < top.Rank) top = f;
        }
        var best = top.Match;
        if (best.Exact) return best;
        return generic || (!options.AllowTies && found.Any(f => f.Match != best && f.Match.Score == best.Score)) ? null : best;
    }

    /// <summary>يصفّي قائمة حسب نص البحث ويرتّبها من الأقرب للأبعد. استخدم <c>Take</c> إذا تبي عدد محدد.</summary>
    public static IReadOnlyList<Match<string>> Search(string? query, IEnumerable<string> candidates, MatchOptions? options = null) =>
        Search(query, candidates, static s => s, null, options);

    /// <summary>يصفّي قائمة كائنات حسب نص البحث ويرتّبها من الأقرب للأبعد.</summary>
    /// <param name="query">نص البحث.</param>
    /// <param name="candidates">القائمة.</param>
    /// <param name="value">النص اللي نبحث فيه، مثل <c>c =&gt; c.Name</c>.</param>
    /// <param name="aliases">أسماء بديلة للعنصر.</param>
    /// <param name="options">الخيارات.</param>
    public static IReadOnlyList<Match<T>> Search<T>(
        string? query, IEnumerable<T> candidates, Func<T, string> value, Func<T, IEnumerable<string>?>? aliases = null, MatchOptions? options = null)
    {
        if (candidates is null) throw new ArgumentNullException(nameof(candidates));
        if (value is null) throw new ArgumentNullException(nameof(value));
        var matcher = new Matcher(query, options ?? new MatchOptions());
        if (matcher.Base.Length == 0) return Array.Empty<Match<T>>();
        var found = new List<(double Rank, int Gap, Match<T> Match)>();
        var index = -1;
        foreach (var item in candidates)
        {
            index++;
            var text = value(item) ?? "";
            var r = matcher.Score(Names(item, text, aliases), true);
            if (!double.IsPositiveInfinity(r.Score)) found.Add((r.Rank, r.Gap, new Match<T>(text, item, index, r.Score, r.Via)));
        }
        return found.OrderBy(f => f.Rank).ThenBy(f => f.Gap).Select(f => f.Match).ToArray();
    }

    /// <summary>يلقى الكلمة داخل نص (حتى لو مشكّل أو فيه أخطاء) ويرجّع النص مقسّم لأجزاء، والنص الأصلي يبقى كما هو بتشكيله.</summary>
    /// <param name="text">النص.</param>
    /// <param name="query">الكلمة.</param>
    /// <param name="fuzzy">يقبل الأخطاء الإملائية.</param>
    /// <param name="options">خيارات المطابقة.</param>
    public static IReadOnlyList<HighlightPart> Highlight(string? text, string? query, bool fuzzy = true, MatchOptions? options = null)
    {
        var src = text ?? "";
        if (src.Length == 0) return Array.Empty<HighlightPart>();
        var q = Clean(string.Concat(Keys(query ?? "")), false, true);
        if (q.Length == 0) return new[] { new HighlightPart(src, false) };

        // النص بعد التطبيع، ومع كل خانة مكان حرفها في الأصل
        var keys = Keys(src);
        var flat = string.Concat(keys);
        var where = new List<int>(flat.Length);
        for (var i = 0; i < src.Length; i++)
        {
            foreach (var _ in keys[i]) where.Add(i);
        }

        var spans = new List<(int Start, int End)>();
        // 1) تطابق مباشر بعد التطبيع
        for (var at = flat.IndexOf(q, StringComparison.Ordinal); at >= 0; at = flat.IndexOf(q, at + 1, StringComparison.Ordinal))
        {
            var last = where[at + q.Length - 1];
            spans.Add((where[at], last + Letters.Size(src, last)));
        }
        // 2) تطابق تقريبي كلمة بكلمة (أخطاء إملائية، حروف متشابهة، بالرياض...)
        if (fuzzy)
        {
            var exact = spans.ToArray();
            var words = Words(src);
            var count = q.Count(c => c == ' ') + 1;
            var o = WithoutKeyboard(options ?? new MatchOptions());
            for (var w = 0; w + count <= words.Count; w++)
            {
                int a = words[w].Start, b = words[w + count - 1].End;
                if (exact.Any(e => e.Start < b && e.End > a)) continue;   // فيها تطابق مباشر: نكتفي فيه
                if (IsMatch(src.Substring(a, b - a), query, o)) spans.Add((a, b));
            }
        }
        if (spans.Count == 0) return new[] { new HighlightPart(src, false) };

        // نمدّ نهاية كل جزء عشان تشمل الحركات اللي بعده، وندمج المتداخل
        var merged = new List<(int Start, int End)>();
        foreach (var span in spans.OrderBy(s => s.Start))
        {
            var end = span.End;
            while (end < src.Length && keys[end].Length == 0 && Letters.IsWord(src, end)) end++;
            if (merged.Count > 0 && span.Start <= merged[merged.Count - 1].End)
            {
                var last = merged[merged.Count - 1];
                merged[merged.Count - 1] = (last.Start, Math.Max(last.End, end));
            }
            else merged.Add((span.Start, end));
        }
        var parts = new List<HighlightPart>();
        var pos = 0;
        foreach (var (start, end) in merged)
        {
            if (start > pos) parts.Add(new HighlightPart(src.Substring(pos, start - pos), false));
            parts.Add(new HighlightPart(src.Substring(start, end - start), true));
            pos = end;
        }
        if (pos < src.Length) parts.Add(new HighlightPart(src.Substring(pos), false));
        return parts;
    }

    /// <summary>نفس Highlight بس يرجّع HTML جاهز، والكلمة داخل &lt;mark&gt;. النص ينحمى من الأكواد (escape).</summary>
    public static string HighlightHtml(string? text, string? query, string tag = "mark", bool fuzzy = true, MatchOptions? options = null)
    {
        var sb = new StringBuilder();
        foreach (var part in Highlight(text, query, fuzzy, options))
        {
            if (part.IsMatch) sb.Append('<').Append(tag).Append('>');
            foreach (var c in part.Text)
            {
                switch (c)
                {
                    case '&': sb.Append("&amp;"); break;
                    case '<': sb.Append("&lt;"); break;
                    case '>': sb.Append("&gt;"); break;
                    case '"': sb.Append("&quot;"); break;
                    case '\'': sb.Append("&#39;"); break;
                    default: sb.Append(c); break;
                }
            }
            if (part.IsMatch) sb.Append("</").Append(tag).Append('>');
        }
        return sb.ToString();
    }

    private static List<string> Names<T>(T item, string value, Func<T, IEnumerable<string>?>? aliases)
    {
        var names = new List<string>(1);
        if (value.Length > 0) names.Add(value);
        if (aliases?.Invoke(item) is { } more) names.AddRange(more.Where(s => !string.IsNullOrEmpty(s)));
        return names;
    }

    private static MatchOptions WithoutKeyboard(MatchOptions o) => new()
    {
        Names = o.Names,
        Tolerance = o.Tolerance,
        IgnoreAlone = o.IgnoreAlone,
        AllowTies = o.AllowTies,
        Prefixes = o.Prefixes,
        Conjunctions = o.Conjunctions,
        Normalize = o.Normalize,
        Keyboard = false,
    };

    // تطبيع كل حرف لحاله (بدون حذف "ال" ولا الرموز) عشان نقدر نرجع لمكانه في النص الأصلي
    private static string[] Keys(string s)
    {
        var keys = new string[s.Length];
        for (var i = 0; i < s.Length;)
        {
            var size = Letters.Size(s, i);
            keys[i] = NormalizeCore(s.Substring(i, size), CharNormalize, false);
            if (size == 2) keys[i + 1] = "";
            i += size;
        }
        return keys;
    }

    private static List<(int Start, int End)> Words(string s)
    {
        var words = new List<(int, int)>();
        for (var i = 0; i < s.Length;)
        {
            var j = i;
            while (j < s.Length && Letters.IsWord(s, j)) j += Letters.Size(s, j);
            if (j > i) words.Add((i, j));
            i = j > i ? j : i + Letters.Size(s, i);
        }
        return words;
    }

    private static string Remove(string s, bool diacritics, bool tatweel)
    {
        StringBuilder? sb = null;
        for (var i = 0; i < s.Length; i++)
        {
            var drop = (diacritics && Letters.IsDiacritic(s[i])) || (tatweel && s[i] == '\u0640');
            if (drop) sb ??= new StringBuilder(s, 0, i, s.Length);
            else sb?.Append(s[i]);
        }
        return sb?.ToString() ?? s;
    }

    private static string Clean(string s, bool punctuation, bool spaces)
    {
        var sb = new StringBuilder(s.Length);
        for (var i = 0; i < s.Length;)
        {
            var size = Letters.Size(s, i);
            var space = Letters.IsSpace(s[i]);
            var symbol = punctuation && !space && !Letters.IsWord(s, i);
            if (spaces && (space || symbol))
            {
                if (sb.Length > 0 && sb[sb.Length - 1] != ' ') sb.Append(' ');
            }
            else if (symbol) sb.Append(' ');
            else sb.Append(s, i, size);
            i += size;
        }
        if (spaces && sb.Length > 0 && sb[sb.Length - 1] == ' ') sb.Length--;
        return sb.ToString();
    }

    // يحذف "ال" لما تكون أداة تعريف فعلاً: "ألمانيا" و"المانيا" ما نلمسهم
    private static string StripArticle(string s, IReadOnlyCollection<string> extra)
    {
        if (s.IndexOf("ال", StringComparison.Ordinal) < 0) return s;
        var sb = new StringBuilder(s.Length);
        for (var i = 0; i < s.Length;)
        {
            var j = i;
            while (j < s.Length && Letters.IsLetterOrMark(s, j)) j += Letters.Size(s, j);
            if (j == i)
            {
                sb.Append(s[i++]);
                continue;
            }
            var word = s.Substring(i, j - i);
            sb.Append(IsArticle(word, extra) ? word.Substring(2) : word);
            i = j;
        }
        return sb.ToString();
    }

    private static bool IsArticle(string word, IReadOnlyCollection<string> extra)
    {
        if (!word.StartsWith("ال", StringComparison.Ordinal)) return false;
        var bare = new StringBuilder(word.Length);
        for (var i = 0; i < word.Length; i += Letters.Size(word, i))
        {
            if (!Letters.IsMark(word, i)) bare.Append(word, i, Letters.Size(word, i));
        }
        var light = Letters.Light(bare.ToString());
        return Letters.CodePoints(light).Length >= 4 && !Letters.KeepAl.Contains(light) && !extra.Any(w => Letters.Light(w) == light);
    }

    private static string BetweenDigits(string s, char zero, params (char From, char To)[] swaps)
    {
        var sb = new StringBuilder(s);
        for (var i = 1; i + 1 < sb.Length; i++)
        {
            foreach (var (from, to) in swaps)
            {
                if (sb[i] == from && IsDigit(sb[i - 1]) && IsDigit(sb[i + 1]))
                {
                    sb[i] = to;
                    break;
                }
            }
        }
        return sb.ToString();

        bool IsDigit(char c) => c >= zero && c <= zero + 9;
    }
}
