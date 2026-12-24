using System;
using System.Collections.Generic;

namespace ArabicMatch;

/// <summary>خيارات التطبيع. كلها شغّالة ما عدا <see cref="Article"/>.</summary>
public sealed class NormalizeOptions
{
    /// <summary>إزالة التشكيل.</summary>
    public bool Diacritics { get; set; } = true;

    /// <summary>إزالة التطويل: مـــرحبا ← مرحبا.</summary>
    public bool Tatweel { get; set; } = true;

    /// <summary>أ إ آ ٱ ← ا.</summary>
    public bool Alef { get; set; } = true;

    /// <summary>ة ← ه.</summary>
    public bool TaMarbuta { get; set; } = true;

    /// <summary>ى ← ي.</summary>
    public bool AlefMaqsura { get; set; } = true;

    /// <summary>ؤ ← و ، ئ ← ي.</summary>
    public bool Hamza { get; set; } = true;

    /// <summary>الحروف الفارسية: ک ← ك ، ی ← ي ، گ ← ك.</summary>
    public bool Persian { get; set; } = true;

    /// <summary>الأرقام العربية والفارسية ← 0-9.</summary>
    public bool Digits { get; set; } = true;

    /// <summary>إزالة الرموز وعلامات الترقيم.</summary>
    public bool Punctuation { get; set; } = true;

    /// <summary>تصغير الحروف اللاتينية.</summary>
    public bool Lowercase { get; set; } = true;

    /// <summary>دمج المسافات وقص الأطراف.</summary>
    public bool Spaces { get; set; } = true;

    /// <summary>حذف "ال" التعريف من بداية الكلمات. في المطابقة شغّال إلا إذا حددته بنفسك.</summary>
    public bool? Article { get; set; }

    /// <summary>كلمات إضافية تبدأ بـ "ال" وهي مو أداة تعريف.</summary>
    public IReadOnlyCollection<string> KeepAl { get; set; } = Array.Empty<string>();
}

/// <summary>خيارات المطابقة والبحث.</summary>
public sealed class MatchOptions
{
    /// <summary>وضع الأسماء: يقبل اختلافات الكتابة بس، ويرفض محمد/محمود ومنير/منيرة. استخدمه لأي قائمة أسماء ناس.</summary>
    public bool Names { get; set; }

    /// <summary>عدد الأخطاء المسموحة حسب طول الكلمة. الافتراضي <see cref="Arabic.DefaultTolerance"/>.</summary>
    public Func<int, double> Tolerance { get; set; } = Arabic.DefaultTolerance;

    /// <summary>كلمات عامة (مثل "مدينة") ما تنقبل لوحدها إلا إذا كانت الاسم كامل. تخص FindBest.</summary>
    public IReadOnlyCollection<string> IgnoreAlone { get; set; } = Array.Empty<string>();

    /// <summary>يرجّع نتيجة حتى لو تطابق عنصرين بنفس الدرجة. تخص FindBest.</summary>
    public bool AllowTies { get; set; }

    /// <summary>يجرب الإجابة كأنها انكتبت واللغة غلط في الكيبورد.</summary>
    public bool Keyboard { get; set; } = true;

    /// <summary>يجرب الإجابة بدون الحروف اللي قبل "ال": بالرياض، والرياض، للمدرسة. الافتراضي: شغّال إلا في وضع الأسماء.</summary>
    public bool? Prefixes { get; set; }

    /// <summary>يجرب الإجابة بدون و ب ل ف في أولها: وجدة، بجدة.</summary>
    public bool Conjunctions { get; set; }

    /// <summary>خيارات التطبيع قبل المقارنة.</summary>
    public NormalizeOptions Normalize { get; set; } = new();
}

/// <summary>لغة الكيبورد اللي نحوّل لها النص.</summary>
public enum KeyboardLanguage
{
    /// <summary>يحدد لحاله.</summary>
    Auto,

    /// <summary>للعربي: hgvdhq ← الرياض.</summary>
    Arabic,

    /// <summary>للإنجليزي: ثةشهم ← email.</summary>
    English,
}

/// <summary>كيف تطابقت النتيجة.</summary>
public enum MatchVia
{
    /// <summary>النص نفسه.</summary>
    Text,

    /// <summary>بعد حذف حروف قبل الكلمة (بالرياض).</summary>
    Prefix,

    /// <summary>بعد تصليح لغة الكيبورد.</summary>
    Keyboard,

    /// <summary>اسم عربي مقابل اسم بحروف لاتينية.</summary>
    Transliteration,
}

/// <summary>نتيجة مطابقة.</summary>
public sealed class Match<T>
{
    internal Match(string value, T item, int index, double score, MatchVia via)
    {
        Value = value;
        Item = item;
        Index = index;
        Score = score;
        Via = via;
    }

    /// <summary>النص اللي تطابق.</summary>
    public string Value { get; }

    /// <summary>العنصر الأصلي.</summary>
    public T Item { get; }

    /// <summary>ترتيبه في القائمة (من 0).</summary>
    public int Index { get; }

    /// <summary>الدرجة: 0 تطابق كامل، والأقل أفضل.</summary>
    public double Score { get; }

    /// <summary>كيف تطابق.</summary>
    public MatchVia Via { get; }

    /// <summary>تطابق كامل بعد التطبيع؟</summary>
    public bool Exact => Score == 0;

    /// <inheritdoc/>
    public override string ToString() => $"{Value} ({Score})";
}

/// <summary>جزء من النص بعد التظليل.</summary>
public readonly struct HighlightPart
{
    internal HighlightPart(string text, bool isMatch)
    {
        Text = text;
        IsMatch = isMatch;
    }

    /// <summary>النص كما هو في الأصل.</summary>
    public string Text { get; }

    /// <summary>هل هذا الجزء هو اللي تطابق؟</summary>
    public bool IsMatch { get; }
}
