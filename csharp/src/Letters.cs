using System.Collections.Generic;
using System.Globalization;
using System.Text;

namespace ArabicMatch;

/// <summary>جداول الحروف وفحصها.</summary>
internal static class Letters
{
    public const string ArabicDigits = "٠١٢٣٤٥٦٧٨٩";
    public const string PersianDigits = "۰۱۲۳۴۵۶۷۸۹";

    /// <summary>كلمات مشهورة تبدأ بـ "ال" وهي جزء من الكلمة (مكتوبة بدون همزة).</summary>
    public static readonly HashSet<string> KeepAl = new(
        ("المانيا البانيا الف الفين الاف الم الام البوم الماس الاسكا الو " +
         "الان الكتروني الكترونيه الكترونيات الغاء الزامي الزاميه الله").Split(' '));

    /// <summary>لوحة المفاتيح العربية القياسية (Arabic 101): الحرف الإنجليزي ← الحرف العربي في نفس المكان.</summary>
    public static readonly Dictionary<char, string> EnglishToArabic = new()
    {
        ['q'] = "ض", ['w'] = "ص", ['e'] = "ث", ['r'] = "ق", ['t'] = "ف", ['y'] = "غ", ['u'] = "ع", ['i'] = "ه", ['o'] = "خ", ['p'] = "ح", ['['] = "ج", [']'] = "د",
        ['a'] = "ش", ['s'] = "س", ['d'] = "ي", ['f'] = "ب", ['g'] = "ل", ['h'] = "ا", ['j'] = "ت", ['k'] = "ن", ['l'] = "م", [';'] = "ك", ['\''] = "ط",
        ['z'] = "ئ", ['x'] = "ء", ['c'] = "ؤ", ['v'] = "ر", ['b'] = "لا", ['n'] = "ى", ['m'] = "ة", [','] = "و", ['.'] = "ز", ['/'] = "ظ", ['`'] = "ذ",
        ['H'] = "أ", ['Y'] = "إ", ['N'] = "آ", ['G'] = "لأ", ['T'] = "لإ", ['B'] = "لآ", ['?'] = "؟", ['K'] = "،", ['P'] = "؛", ['J'] = "ـ",
    };

    public static readonly Dictionary<string, char> ArabicToEnglish = Reverse();

    // حروف تتلخبط في الكتابة واللهجة
    private static readonly HashSet<(int, int)> ConfusablePairs = Pairs("ضظ", "ذز", "ذد", "ثس", "ثت", "صس", "طت", "قغ", "حه");

    public static bool AreConfusable(int a, int b) => ConfusablePairs.Contains((a, b));

    /// <summary>التشكيل والعلامات القرآنية والألف الخنجرية.</summary>
    public static bool IsDiacritic(char c) =>
        c >= '\u0610' && c <= '\u06ED' &&
        (c <= '\u061A' || (c >= '\u064B' && c <= '\u065F') || c == '\u0670' ||
         (c >= '\u06D6' && c <= '\u06DC') || (c >= '\u06DF' && c <= '\u06E8') || c >= '\u06EA');

    public static bool IsAlef(char c) => c is '\u0623' or '\u0625' or '\u0622' or '\u0671';

    public static bool IsSpace(char c) => c == '\uFEFF' || (c != '\u0085' && char.IsWhiteSpace(c));

    public static bool IsBasicLatin(char c) => c is (>= 'a' and <= 'z') or (>= 'A' and <= 'Z');

    public static bool HasArabic(string s)
    {
        foreach (var c in s)
        {
            if (c is >= '\u0600' and <= '\u06FF') return true;
        }
        return false;
    }

    public static bool HasLatin(string s)
    {
        foreach (var c in s)
        {
            if (IsBasicLatin(c)) return true;
        }
        return false;
    }

    public static bool IsMark(string s, int i) =>
        CharUnicodeInfo.GetUnicodeCategory(s, i) is UnicodeCategory.NonSpacingMark or UnicodeCategory.SpacingCombiningMark or UnicodeCategory.EnclosingMark;

    public static bool IsLetterOrMark(string s, int i) => char.IsLetter(s, i) || IsMark(s, i);

    public static bool IsWord(string s, int i) => IsLetterOrMark(s, i) || char.IsNumber(s, i);

    /// <summary>كم خانة ياخذ الحرف في مكانه: 2 للإيموجي وأمثاله، و1 لغيرها.</summary>
    public static int Size(string s, int i) => char.IsHighSurrogate(s[i]) && i + 1 < s.Length && char.IsLowSurrogate(s[i + 1]) ? 2 : 1;

    public static int[] CodePoints(string s)
    {
        var list = new List<int>(s.Length);
        for (var i = 0; i < s.Length;)
        {
            var size = Size(s, i);
            list.Add(size == 2 ? char.ConvertToUtf32(s[i], s[i + 1]) : s[i]);
            i += size;
        }
        return list.ToArray();
    }

    /// <summary>توحيد خفيف لمقارنة الكلمات بقائمة <see cref="KeepAl"/>.</summary>
    public static string Light(string word)
    {
        var sb = new StringBuilder(word.Length);
        foreach (var c in word) sb.Append(IsAlef(c) ? 'ا' : c == 'ة' ? 'ه' : c == 'ى' ? 'ي' : c);
        return sb.ToString();
    }

    public static string WesternDigits(string s)
    {
        StringBuilder? sb = null;
        for (var i = 0; i < s.Length; i++)
        {
            var c = s[i];
            var d = c is >= '٠' and <= '٩' ? c - '٠' : c is >= '۰' and <= '۹' ? c - '۰' : -1;
            if (d < 0) continue;
            sb ??= new StringBuilder(s);
            sb[i] = (char)('0' + d);
        }
        return sb?.ToString() ?? s;
    }

    private static Dictionary<string, char> Reverse()
    {
        var map = new Dictionary<string, char>();
        foreach (var pair in EnglishToArabic)
        {
            if (!map.ContainsKey(pair.Value)) map[pair.Value] = char.ToLowerInvariant(pair.Key);
        }
        return map;
    }

    private static HashSet<(int, int)> Pairs(params string[] pairs)
    {
        var set = new HashSet<(int, int)>();
        foreach (var p in pairs)
        {
            set.Add((p[0], p[1]));
            set.Add((p[1], p[0]));
        }
        return set;
    }
}
