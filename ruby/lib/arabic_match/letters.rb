# frozen_string_literal: true

module ArabicMatch
  # جداول الحروف
  module Letters
    # التشكيل والعلامات القرآنية والألف الخنجرية
    DIACRITICS = /[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06DC\u06DF-\u06E8\u06EA-\u06ED]/.freeze
    SPACE = "\\t-\\r \\u00A0\\u1680\\u2000-\\u200A\\u2028\\u2029\\u202F\\u205F\\u3000\\uFEFF"
    ARABIC = /[\u0600-\u06FF]/.freeze
    LATIN = /[a-zA-Z]/.freeze

    ARABIC_DIGITS = "٠١٢٣٤٥٦٧٨٩"
    PERSIAN_DIGITS = "۰۱۲۳۴۵۶۷۸۹"
    WESTERN_DIGITS = "0123456789"

    # كلمات مشهورة تبدأ بـ "ال" وهي جزء من الكلمة (مكتوبة بدون همزة)
    KEEP_AL = %w[
      المانيا البانيا الف الفين الاف الم الام البوم الماس الاسكا الو
      الان الكتروني الكترونيه الكترونيات الغاء الزامي الزاميه الله
    ].freeze

    # لوحة المفاتيح العربية القياسية (Arabic 101): الحرف الإنجليزي ← الحرف العربي في نفس المكان
    ENGLISH_TO_ARABIC = {
      "q" => "ض", "w" => "ص", "e" => "ث", "r" => "ق", "t" => "ف", "y" => "غ", "u" => "ع", "i" => "ه", "o" => "خ",
      "p" => "ح", "[" => "ج", "]" => "د", "a" => "ش", "s" => "س", "d" => "ي", "f" => "ب", "g" => "ل", "h" => "ا",
      "j" => "ت", "k" => "ن", "l" => "م", ";" => "ك", "'" => "ط", "z" => "ئ", "x" => "ء", "c" => "ؤ", "v" => "ر",
      "b" => "لا", "n" => "ى", "m" => "ة", "," => "و", "." => "ز", "/" => "ظ", "`" => "ذ", "H" => "أ", "Y" => "إ",
      "N" => "آ", "G" => "لأ", "T" => "لإ", "B" => "لآ", "?" => "؟", "K" => "،", "P" => "؛", "J" => "ـ"
    }.freeze
    # أول حرف إنجليزي في الترتيب يفوز
    ARABIC_TO_ENGLISH = ENGLISH_TO_ARABIC.each_with_object({}) { |(en, ar), map| map[ar] ||= en.downcase }.freeze

    # حروف تتلخبط في الكتابة واللهجة
    CONFUSABLE = %w[ضظ ذز ذد ثس ثت صس طت قغ حه].each_with_object({}) do |pair, map|
      a, b = pair.codepoints
      map[[a, b]] = map[[b, a]] = true
    end.freeze
    # نفس الجدول برقم واحد، أسرع في الحلقات
    CONFUSABLE_KEYS = CONFUSABLE.to_h { |(a, b), _| [(a << 16) | b, true] }.freeze

    module_function

    def text(value)
      s = value.to_s
      # نص من ملف أو شبكة ما انحدد ترميزه
      s = s.dup.force_encoding(Encoding::UTF_8) if [Encoding::BINARY, Encoding::US_ASCII].include?(s.encoding)
      s = s.encode(Encoding::UTF_8, invalid: :replace, undef: :replace) unless s.encoding == Encoding::UTF_8
      s.valid_encoding? ? s : s.scrub
    end

    def arabic?(s)
      ARABIC.match?(s)
    end

    def latin?(s)
      LATIN.match?(s)
    end
  end
  private_constant :Letters
end
