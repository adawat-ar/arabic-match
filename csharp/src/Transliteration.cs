using System;
using System.Collections.Generic;
using System.Text;

namespace ArabicMatch;

/// <summary>
/// مطابقة الأسماء بين الكتابة العربية واللاتينية: محمد = Mohammed = Muhammad = Mo7amed.
/// نحوّل الاسمين لوحدات صوتية، ونحسب أقل تكلفة لمطابقتها حرف بحرف.
/// الحركات القصيرة ما تنكتب بالعربي، فحرف علة قصير في الاسم اللاتيني ما يُحسب خطأ.
/// أما الحرف الطويل (ا و ي) والتاء المربوطة فلازم يقابلها حرف علة مناسب، عشان حسن ≠ حسين ومنير ≠ منيرة.
/// </summary>
internal static class Transliteration
{
    // الحرف اللاتيني (أو الرقم في العربيزي) ← الحروف العربية اللي ممكن يمثّلها
    private static readonly Dictionary<string, string> Consonants = new()
    {
        ["b"] = "ب", ["p"] = "ب", ["t"] = "تطة", ["th"] = "ثذظت", ["j"] = "ج", ["dj"] = "ج", ["g"] = "جقغك", ["h"] = "حهة", ["kh"] = "خ",
        ["d"] = "دض", ["dh"] = "ذضظ", ["r"] = "ر", ["z"] = "زذظ", ["s"] = "سصث", ["sh"] = "ش", ["ch"] = "ش", ["gh"] = "غ", ["f"] = "ف",
        ["v"] = "ف", ["ph"] = "ف", ["q"] = "قك", ["k"] = "كق", ["c"] = "كقس", ["l"] = "ل", ["m"] = "م", ["n"] = "ن", ["w"] = "و", ["y"] = "ي",
        ["2"] = "ء", ["3"] = "ع", ["5"] = "خ", ["6"] = "ط", ["7"] = "ح", ["8"] = "ق", ["9"] = "ص",
    };

    private static readonly Dictionary<string, char> Vowels = new()
    {
        ["a"] = 'a', ["e"] = 'i', ["i"] = 'i', ["o"] = 'u', ["u"] = 'u',
        ["aa"] = 'a', ["ee"] = 'i', ["ii"] = 'i', ["ei"] = 'i', ["ai"] = 'i', ["ay"] = 'i', ["ie"] = 'i', ["ey"] = 'i',
        ["oo"] = 'u', ["ou"] = 'u', ["uu"] = 'u', ["oe"] = 'u',
    };

    // الأطول أول: "أبو" قبل "أ"
    private static readonly string[] CompoundHeads = { "عبد", "ابو", "أبو", "ابي", "أبي", "ام", "أم", "" };

    private const string Sun = "تثدذرزسشصضطظلن";

    private enum Kind { Consonant, Vowel, Glottal, Other, Long, TaMarbuta, ArticleAlef, ArticleLam }

    /// <param name="text">الحرف</param>
    /// <param name="kind">نوعه</param>
    /// <param name="drop">تكلفة حذفه إذا ما يقابله شي في الاسم الثاني</param>
    /// <param name="strongU">"ou" في آخر الكلمة ما تقابل "ع": Masoud ≠ مسعد</param>
    /// <param name="weakE">"e" بعد "a" كسرة مو ياء: Salem ≠ سليم. إلا إذا لصقت فيها: Ismael = إسماعيل</param>
    /// <param name="servant">أسماء "عبد": Abdou Khalik = عبد الخالق ، وما فيها لبس بين Hakem وحكيم</param>
    private readonly struct Unit(string text, Kind kind, double drop, bool strongU = false, bool weakE = false, bool servant = false)
    {
        public bool StrongU { get; } = strongU;
        public bool WeakE { get; } = weakE;
        public bool Servant { get; } = servant;
        public string Text { get; } = text;
        public Kind Kind { get; } = kind;
        public double Drop { get; } = drop;
    }

    public static double Distance(string latin, string arabic)
    {
        var units = ArabicUnits(arabic);
        var best = double.PositiveInfinity;
        for (var reading = 0; reading < 4; reading++)
        {
            best = Math.Min(best, Align(LatinUnits(latin, (reading & 1) != 0, (reading & 2) != 0), units));
        }
        return best;
    }

    // split: نقرأ "ai" حرفين (Ismail) ، apart: نقرأ "sh" حرفين (Ishaq = إسحاق)
    private static List<Unit> LatinUnits(string text, bool split, bool apart)
    {
        var units = new List<Unit>(text.Length);
        var word = new StringBuilder(text.Length);
        for (var i = 0; i <= text.Length; i++)
        {
            var raw = i < text.Length ? text[i] : ' ';
            var c = raw == '\u0130' ? 'i' : raw == '\u212A' ? 'k' : raw is >= 'A' and <= 'Z' ? (char)(raw + 32) : raw == '’' ? '\'' : raw;
            if (c is (>= 'a' and <= 'z') or (>= '0' and <= '9') or '\'')
            {
                if (c != 'y' || word.Length == 0 || word[word.Length - 1] != 'y') word.Append(c);   // Sayyid ← Sayid
                // İ حرفين (i ونقطة)، والنقطة تفصل مثل باقي النسخ
                if (raw != '\u0130') continue;
            }
            foreach (var u in LatinWord(word.ToString(), split, apart))
            {
                // Abdur Rahman ← Abdurahman
                if (units.Count == 0 || units[units.Count - 1].Text != u.Text || !Consonants.ContainsKey(u.Text)) units.Add(u);
            }
            word.Clear();
        }
        return units;
    }

    private static List<Unit> LatinWord(string s, bool split, bool apart)
    {
        var units = new List<Unit>(s.Length);
        for (var i = 0; i < s.Length;)
        {
            var u = s.Substring(i, Math.Min(2, s.Length - i));
            if ((!Consonants.ContainsKey(u) && !Vowels.ContainsKey(u)) || (apart && u is "kh" or "gh" or "sh" or "th" or "dh")) u = s.Substring(i, 1);
            i += u.Length;
            if (split && u is "ai" or "ei" or "ay" or "ey" or "ie" or "oe")   // Ismail: "ai" ممكن تكون حرفين (ا ، ي)
            {
                // حرف من "ai" ما يقابله شي: Hussein ≠ حسن
                units.Add(new Unit(u.Substring(0, 1), Kind.Vowel, 0.5));
                units.Add(new Unit(u[1] == 'y' ? "i" : u.Substring(1), Kind.Vowel, 0.5));
                continue;
            }
            if (Consonants.ContainsKey(u))
            {
                if (units.Count > 0 && units[units.Count - 1].Text == u) continue;   // mm ← m
                units.Add(new Unit(u, Kind.Consonant, 1));
            }
            else if (Vowels.ContainsKey(u)) units.Add(new Unit(u, Kind.Vowel, u.Length == 1 ? 0 : 1));
            else if (u == "'") units.Add(new Unit(u, Kind.Glottal, 0));
            else units.Add(new Unit(u, Kind.Other, 1));
        }
        return MarkWritten(units);
    }

    /*
     * حرف العلة القصير عادةً ما ينكتب بالعربي، فإذا ما لقى مقابل ما نحسبه خطأ. نستثني الأماكن اللي لازم ينكتب فيها:
     * - أول الكلمة: Ahmed ≠ الحميد ، وآخرها: Maliki ≠ الملك
     * - "u" في آخر مقطع: Mahmud ≠ محمد. إلا إذا قبلها "u": Yusuf = يوسف
     * - "a" بعد "iy" أو "i" في أول الكلمة: Ziyad ≠ زيد
     * - "i" قبل "a" في آخرها: Nadia ≠ ندى
     */
    private static List<Unit> MarkWritten(List<Unit> units)
    {
        var end = units.Count - 1;
        var vowels = new List<int>();
        for (var i = 0; i <= end; i++)
        {
            if (units[i].Kind == Kind.Vowel) vowels.Add(i);
        }
        var earlier = vowels.Count > 1 ? units[vowels[vowels.Count - 2]].Text : "";
        var marked = new List<Unit>(units.Count);
        for (var i = 0; i <= end; i++)
        {
            var x = units[i];
            var u = x.Text;
            var before = i > 0 ? units[i - 1].Text : "";
            // حرف العلة الأخير في الكلمة وبعده حرف واحد
            var closing = vowels.Count > 0 && i == vowels[vowels.Count - 1] && i == end - 1;
            var drop = x.Drop;
            if (x.Kind == Kind.Vowel && drop == 0)
            {
                var written = i == 0
                    || (i == end && u != "e" && !(before == "h" && u == "a"))   // Taha = طه
                    || (IsU(u) && closing && earlier.Length > 0 && !IsU(earlier))
                    || (u == "a" && i > 1 && i < end && before == "y" && (vowels[0] == i || vowels[0] == i - 2))   // Zyad ، Ziyad
                    || (u == "a" && i > 1 && i < end && before == "i" && vowels[0] == i - 1)   // Ziad
                    || (u == "i" && i == end - 1 && units[end].Text == "a");
                if (written) drop = 0.7;
            }
            if (u == "h" && i == end) drop = 0.5;   // Fatimah
            if (u == "w" && i < end && IsU(units[i + 1].Text)) drop = 0.3;   // Dawood = داود
            marked.Add(new Unit(u, x.Kind, drop, IsU(u) && closing && i > 1, u == "e" && closing && earlier == "a" && before != "a"));
        }
        return marked;

        static bool IsU(string text) => Vowels.TryGetValue(text, out var v) && v == 'u';
    }

    private static List<Unit> ArabicUnits(string text)
    {
        var sb = new StringBuilder(text.Length);
        foreach (var c in text)
        {
            if (Letters.IsDiacritic(c) || c is '\u0640' or '\u06DD' or '\u06DE' or '\u06E9') continue;
            sb.Append(c is >= '\u0621' and <= '\u064A' ? c : ' ');
        }
        var all = new List<Unit>();
        var previous = "";
        foreach (var word in sb.ToString().Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries))
        {
            var start = 0;
            var servant = false;
            // "ال" التعريف، حتى داخل الأسماء المركّبة: عبدالرحمن ، أبوبكر
            foreach (var head in CompoundHeads)
            {
                if (word.Length < head.Length + 4 || !word.StartsWith(head + "ال", StringComparison.Ordinal)) continue;
                servant = (head.Length > 0 ? head : previous) == "عبد";
                foreach (var c in head) all.Add(ArabicUnit(c, all.Count == 0, false));
                all.Add(new Unit("ا", Kind.ArticleAlef, 0));   // Abdurrahman ، Abd Rahman
                all.Add(new Unit("ل", Kind.ArticleLam, 0, servant: servant));
                start = head.Length + 2;
                break;
            }
            for (var i = start; i < word.Length; i++)
            {
                var u = ArabicUnit(word[i], i == start, i == word.Length - 1, start > 0);
                all.Add(new Unit(u.Text, u.Kind, u.Drop, servant: servant));
            }
            // حرف علة لاتيني واحد يغطي الحرفين: Adel = عادل ، Isa = عيسى. بس Ali ≠ عالي
            if (word.Length > start + 1 && word[start] is 'ع' or 'ء' or 'أ' or 'إ' or 'آ' && word[start + 1] is 'ا' or 'و' or 'ي' &&
                !(word[start + 1] == 'ا' && word[word.Length - 1] == 'ي'))
            {
                var first = all.Count - (word.Length - start);
                all[first] = new Unit(all[first].Text, all[first].Kind, 0.3, servant: servant);
            }
            previous = word;
        }
        // الحرف المكرر يصير واحد (الله ، محمّد بعد حذف الشدة)
        var units = new List<Unit>(all.Count);
        for (var i = 0; i < all.Count; i++)
        {
            var u = all[i];
            if (i > 0 && all[i - 1].Text == u.Text && all[i - 1].Kind != Kind.ArticleLam && u.Kind is not (Kind.Long or Kind.ArticleLam)) continue;
            units.Add(u);
        }
        // لام "ال" تختفي قبل الحروف الشمسية بس: Abdurrahman ، Ash-Shehri. أما Ahmed ≠ الحميد
        for (var i = 0; i < units.Count; i++)
        {
            if (units[i].Kind != Kind.ArticleLam) continue;
            var free = units[i].Servant || (i + 1 < units.Count && Sun.IndexOf(units[i + 1].Text[0]) >= 0);
            units[i] = new Unit(units[i].Text, Kind.ArticleLam, free ? 0 : 1);
        }
        return units;
    }

    private static Unit ArabicUnit(char c, bool first, bool last, bool afterAl = false)
    {
        var text = c.ToString();
        if (c is 'ع' or 'ء' or 'أ' or 'إ' or 'آ' or 'ئ' or 'ؤ' || (c == 'ا' && first && !afterAl))
        {
            return new Unit(text, Kind.Glottal, first ? 0.7 : 0.3);   // علي ≠ عالي ، بس Ismail = إسماعيل
        }
        return c switch
        {
            'ا' or 'ى' or 'و' or 'ي' => new Unit(text, Kind.Long, 1),
            'ة' => new Unit(text, Kind.TaMarbuta, 1),
            'ه' when last => new Unit(text, Kind.Consonant, 0.5),
            _ => new Unit(text, Kind.Consonant, 1),
        };
    }

    private static double Substitute(Unit latin, Unit arabic)
    {
        switch (latin.Kind)
        {
            case Kind.Consonant:
                return Consonants[latin.Text].IndexOf(arabic.Text[0]) >= 0 ? 0 : 1;
            case Kind.Glottal:
                return arabic.Kind == Kind.Glottal ? 0 : 1;
            case Kind.Vowel:
                var v = Vowels[latin.Text];
                return arabic.Kind switch
                {
                    Kind.Glottal => latin.StrongU && arabic.Text != "ؤ" ? 0.7 : 0,
                    Kind.ArticleAlef => 0,
                    Kind.Long when arabic.Text == "ي" && latin.WeakE && !arabic.Servant => 0.7,
                    Kind.Long => v == (arabic.Text[0] switch { 'و' => 'u', 'ي' => 'i', _ => 'a' }) ? 0 : 1,
                    Kind.TaMarbuta => v == 'a' || latin.Text == "e" ? 0 : 1,
                    // الهاء في آخر الكلمة: Fatima = فاطمه ، Abdulla = عبدالله
                    _ => arabic.Text == "ه" && arabic.Drop == 0.5 && (v == 'a' || latin.Text == "e") ? 0 : 1,
                };
            default:
                return 1;
        }
    }

    private static double Align(List<Unit> latin, List<Unit> arabic)
    {
        if (latin.Count == 0 || arabic.Count == 0) return double.PositiveInfinity;
        var prev = new double[arabic.Count + 1];
        var cur = new double[arabic.Count + 1];
        for (var j = 0; j < arabic.Count; j++)
        {
            prev[j + 1] = prev[j] + arabic[j].Drop;
            // "ال" كلها ممكن ما تنكتب باللاتيني: Qahtani = القحطاني
            if (arabic[j].Kind == Kind.ArticleLam) prev[j + 1] = Math.Min(prev[j + 1], prev[j - 1]);
        }
        foreach (var l in latin)
        {
            cur[0] = prev[0] + l.Drop;
            for (var j = 0; j < arabic.Count; j++)
            {
                cur[j + 1] = Math.Min(
                    Math.Min(prev[j + 1] + l.Drop, cur[j] + arabic[j].Drop),
                    prev[j] + Substitute(l, arabic[j]));
                if (arabic[j].Kind == Kind.ArticleLam) cur[j + 1] = Math.Min(cur[j + 1], cur[j - 1]);
            }
            (prev, cur) = (cur, prev);
        }
        return Math.Floor(prev[arabic.Count] * 10 + 0.5) / 10;
    }
}
