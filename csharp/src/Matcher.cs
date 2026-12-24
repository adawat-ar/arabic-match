using System;
using System.Collections.Generic;
using System.Text.RegularExpressions;

namespace ArabicMatch;

/// <summary>يجهّز الإجابة مرة وحدة، ويعطي درجة كل عنصر في القائمة.</summary>
internal sealed class Matcher
{
    private const double None = double.PositiveInfinity;

    // حروف قبل "ال": بالرياض، والرياض، للمدرسة
    private static readonly Regex Prefix = new(@"(^|\s)(?:[وفبك]ال|لل)(?=\S{3,})", RegexOptions.CultureInvariant);
    private static readonly Regex Conjunction = new(@"(^|\s)[وبلف](?=\S{3,})", RegexOptions.CultureInvariant);
    private static readonly Regex Compound = new("(عبد|ابو|ابي|ام)ال", RegexOptions.CultureInvariant);

    private readonly string _query;
    private readonly MatchOptions _options;
    private readonly bool _latin;
    private readonly bool _arabic;
    private readonly List<Variant> _variants = new();

    public Matcher(string? query, MatchOptions options)
    {
        _query = query ?? "";
        _options = options;
        Base = Norm(_query);
        _variants.Add(new Variant(Base, 0, MatchVia.Text));
        Add(Norm(_query, false), 0, MatchVia.Text);   // نقارن كمان مع "ال" (المانيا = ألمانيا)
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

    public (double Score, MatchVia Via) Score(List<string> names, bool startsWith)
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
        var best = None;
        var via = MatchVia.Text;
        foreach (var key in keys)
        {
            foreach (var v in _variants)
            {
                var d = ScorePair(v, key);
                // بداية الكلمة تكفي في البحث
                if (startsWith && d == None && v.Text.Length > 0 && key.StartsWith(v.Text, StringComparison.Ordinal)) d = 2;
                d += v.Penalty;
                if (d < best) (best, via) = (d, v.Via);
            }
        }
        if (_options.Names)
        {
            var d = Transliterated(names);
            if (d < best) (best, via) = (d, MatchVia.Transliteration);
        }
        return (best, via);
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
     * درجة المطابقة (الأقل أفضل):
     * 0 تطابق كامل، 1 الاسم موجود داخل الإجابة، 2 الإجابة جزء من الاسم،
     * 3+ تطابق مع أخطاء إملائية (الحرف الشبيه = نص خطأ)، None ما فيه تطابق
     */
    private double ScorePair(Variant v, string m)
    {
        var n = v.Text;
        if (n == m) return 0;
        var mc = Compact(m);
        if (v.Compact == mc) return 0;
        // وضع الأسماء: الاسم لازم يكون كلمة كاملة، مو جزء من كلمة
        if (_options.Names ? m.Length >= 3 && ContainsWord(n, m) : m.Length >= 4 && Contains(n, m)) return 1;
        if (m.Length >= 3 && Array.IndexOf(v.Tokens, m) >= 0) return 1;
        if (n.Length >= 4 && ContainsWord(m, n)) return 2;
        var best = None;
        if (v.Compact.Length >= 3 && mc.Length >= 3) best = Near(v.Compact, mc);
        if (m.Length >= 3)
        {
            foreach (var t in v.Tokens)
            {
                if (t != n) best = Math.Min(best, Near(t, m));
            }
        }
        return best;
    }

    private double Near(string a, string b)
    {
        int la = CoreLength(a), lb = CoreLength(b), shortest = Math.Min(la, lb);
        double limit;
        if (_options.Names)
        {
            limit = shortest <= 6 ? 0.5 : 1;   // حرف شبيه واحد أو همزة للأسماء القصيرة، واثنين للطويلة، وما فيه غيرها
        }
        else
        {
            limit = Math.Min(_options.Tolerance(la), _options.Tolerance(lb));
            if (limit == 0 && shortest >= 3) limit = 0.5;   // الكلمات القصيرة تقبل حرف شبيه واحد بس
        }
        var d = Arabic.Distance(a, b, confusable: true, names: _options.Names);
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
