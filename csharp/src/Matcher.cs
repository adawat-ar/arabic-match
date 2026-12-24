using System;
using System.Collections.Generic;
using System.Text.RegularExpressions;

namespace ArabicMatch;

/// <summary>يجهّز الإجابة مرة وحدة، ويعطي درجة كل عنصر في القائمة.</summary>
internal sealed class Matcher
{
    private const double None = double.PositiveInfinity;

    // ترتيب النتائج: اللي يغطي جزء صغير من الإجابة ينزل تحت اللي يطابقها كاملة مع خطأ إملائي
    private const double PartPenalty = 4.5;

    // حروف قبل "ال": بالرياض، والرياض، للمدرسة
    private static readonly Regex Prefix = new(@"(^|\s)(?:[وفبك]ال|لل)(?=\S{3,})", RegexOptions.CultureInvariant);
    private static readonly Regex Conjunction = new(@"(^|\s)[وبلف](?=\S{3,})", RegexOptions.CultureInvariant);
    private static readonly Regex Compound = new("(عبد|ابو|ابي|ام)ال", RegexOptions.CultureInvariant);

    private readonly string _query;
    private readonly MatchOptions _options;
    private readonly bool _latin;
    private readonly bool _arabic;
    private readonly List<Variant> _variants = new();
    private readonly int _length;

    public Matcher(string? query, MatchOptions options)
    {
        _query = query ?? "";
        _options = options;
        Base = Norm(_query);
        _variants.Add(new Variant(Base, 0, MatchVia.Text));
        Add(Norm(_query, false), 0, MatchVia.Text);   // نقارن كمان مع "ال" (المانيا = ألمانيا)
        _length = _variants[_variants.Count - 1].Text.Length;
        if (options.Prefixes ?? !options.Names)
        {
            Add(Prefix.Replace(Base, "$1"), 1, MatchVia.Prefix);
            // و ب ل ف بدون "ال": مطفية افتراضياً لأنها غالباً من أصل الكلمة (وردة، وزير، بحر)
            if (options.Conjunctions) Add(Conjunction.Replace(Base, "$1"), 1, MatchVia.Prefix);
        }
        bool hasArabic = Letters.HasArabic(_query), hasLatin = Letters.HasLatin(_query);
        _latin = hasLatin && !hasArabic;
        _arabic = hasArabic && !hasLatin;
        if (options.Keyboard && (_latin || _arabic))
        {
            Add(Norm(Arabic.FixKeyboard(_query, _latin ? KeyboardLanguage.Arabic : KeyboardLanguage.English)), 1, MatchVia.Keyboard);
        }
    }

    /// <summary>الإجابة بعد التطبيع.</summary>
    public string Base { get; }

    public string Norm(string text, bool article = true) =>
        Arabic.NormalizeCore(text, _options.Normalize, article && (_options.Normalize.Article ?? true));

    /// <summary>الدرجة، والرقم اللي نرتّب عليه، وكيف تطابق، وفرق الطول.</summary>
    public (double Score, double Rank, MatchVia Via, int Gap) Score(List<string> names, bool searching)
    {
        var keys = new List<string>(names.Count * 2);
        for (var pass = 0; pass < 2; pass++)
        {
            foreach (var name in names)
            {
                var key = Norm(name, pass == 0);
                if (!keys.Contains(key)) keys.Add(key);
            }
        }
        double best = None, bestRank = None;
        var via = MatchVia.Text;
        foreach (var key in keys)
        {
            foreach (var v in _variants)
            {
                var (d, part) = ScorePair(v, key, searching);
                // بداية الكلمة تكفي في البحث
                if (searching && d == None && v.Text.Length > 0 && key.StartsWith(v.Text, StringComparison.Ordinal)) d = 2;
                d += v.Penalty;
                var rank = d + (part ? PartPenalty : 0);
                if (rank < bestRank) (best, bestRank, via) = (d, rank, v.Via);
            }
        }
        if (_options.Names)
        {
            var d = Transliterated(names);
            if (d < bestRank) (best, bestRank, via) = (d, d, MatchVia.Transliteration);
        }
        var gap = int.MaxValue;   // عند التساوي: الأقرب في الطول
        foreach (var key in keys) gap = Math.Min(gap, Math.Abs(key.Length - _length));
        return (best, bestRank, via, gap);
    }

    private void Add(string text, int penalty, MatchVia via)
    {
        if (text.Length < 2 || (text.Length == 2 && Letters.Size(text, 0) == 2)) return;
        foreach (var v in _variants)
        {
            if (v.Text == text) return;
        }
        _variants.Add(new Variant(text, penalty, via));
    }

    /*
     * درجة المطابقة (الأقل أفضل)، وهل العنصر يغطي جزء صغير من الإجابة:
     * 0 تطابق كامل، 1 الاسم موجود داخل الإجابة، 2 الإجابة جزء من الاسم،
     * 3+ تطابق مع أخطاء إملائية (الحرف الشبيه = نص خطأ)، None ما فيه تطابق
     */
    private (double Score, bool Part) ScorePair(Variant v, string m, bool searching)
    {
        var n = v.Text;
        if (n == m) return (0, false);
        var mc = Compact(m);
        if (v.Compact == mc) return (0, false);
        var part = mc.Length < v.Compact.Length * 0.6;   // "الأمير سلطان" من "مطار الأمير سلطان بن عبدالعزيز"
        // وضع الأسماء: الاسم لازم يكون كلمة كاملة، مو جزء من كلمة
        if (_options.Names ? m.Length >= 3 && ContainsWord(n, m) : m.Length >= 4 && Contains(n, m)) return (1, part);
        if (m.Length >= 3 && Array.IndexOf(v.Tokens, m) >= 0) return (1, part);
        if (n.Length >= 4 && ContainsWord(m, n)) return (2, false);
        var best = None;
        var bestPart = false;
        if (v.Compact.Length >= 3 && mc.Length >= 3) best = Near(v.Compact, mc, searching);
        if (m.Length >= 3)
        {
            foreach (var t in v.Tokens)
            {
                if (t == n) continue;
                var d = Near(t, m, false);
                if (d < best) (best, bestPart) = (d, part);
            }
        }
        return (best, bestPart);
    }

    // loose: في البحث نمشي على الكلمة الأطول، عشان "قال" تلقى "قيال"
    private double Near(string a, string b, bool loose)
    {
        int la = CoreLength(a), lb = CoreLength(b), shortest = Math.Min(la, lb);
        double limit;
        if (_options.Names)
        {
            limit = shortest <= 6 ? 0.5 : 1;   // حرف شبيه واحد أو همزة للأسماء القصيرة، واثنين للطويلة، وما فيه غيرها
        }
        else
        {
            double ta = _options.Tolerance(la), tb = _options.Tolerance(lb);
            limit = loose ? Math.Max(ta, tb) : Math.Min(ta, tb);
            if (limit == 0 && shortest >= 3) limit = 0.5;   // الكلمات القصيرة تقبل حرف شبيه واحد بس
        }
        if (Math.Abs(a.Length - b.Length) * 0.5 > limit) return None;   // فرق الطول لحاله يتعدّى المسموح
        var d = Arabic.EditDistance(a, b, _options.Names, true, limit);
        return d <= limit ? 3 + d : None;
    }

    // اسم لاتيني مقابل اسم عربي (أو العكس): Mohammed = محمد
    private double Transliterated(List<string> names)
    {
        var best = None;
        if (!_latin && !_arabic) return best;
        foreach (var name in names)
        {
            bool arabic = Letters.HasArabic(name), latin = Letters.HasLatin(name);
            if (arabic == latin || latin == _latin) continue;
            var d = _latin ? Transliteration.Distance(_query, name) : Transliteration.Distance(name, _query);
            if (d <= 0.6) best = Math.Min(best, 3 + d);
        }
        return best;
    }

    private static bool Contains(string text, string part) => text.IndexOf(part, StringComparison.Ordinal) >= 0;

    private static bool ContainsWord(string text, string word)
    {
        for (var at = text.IndexOf(word, StringComparison.Ordinal); at >= 0; at = text.IndexOf(word, at + 1, StringComparison.Ordinal))
        {
            var end = at + word.Length;
            if ((at == 0 || text[at - 1] == ' ') && (end == text.Length || text[end] == ' ')) return true;
        }
        return false;
    }

    // الأسماء المركّبة: عبدالرحمن = عبد الرحمن ، ابومحمد = أبو محمد
    private static string Compact(string x)
    {
        x = x.Replace(" ", "");
        return Contains(x, "ال") ? Compound.Replace(x, "$1") : x;
    }

    // الطول يُحسب بدون "ال" عشان "الليل" و"الخيل" ما يتطابقون بسببها
    private static int CoreLength(string x)
    {
        var length = x.Length;
        for (var i = 0; i + 3 < x.Length; i++)
        {
            if (x[i] == 'ا' && x[i + 1] == 'ل' && (i == 0 || x[i - 1] == ' ') && !Letters.IsSpace(x[i + 2]) && !Letters.IsSpace(x[i + 3])) length -= 2;
        }
        return length;
    }

    private sealed class Variant
    {
        public Variant(string text, int penalty, MatchVia via)
        {
            Text = text;
            Penalty = penalty;
            Via = via;
            Compact = Matcher.Compact(text);
            Tokens = Array.FindAll(text.Split(' '), t => t.Length >= 3);
        }

        public string Text { get; }
        public string Compact { get; }
        public int Penalty { get; }
        public MatchVia Via { get; }
        public string[] Tokens { get; }
    }
}
