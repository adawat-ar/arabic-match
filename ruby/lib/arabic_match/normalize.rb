# frozen_string_literal: true

module ArabicMatch
  # خطوات التطبيع
  module Normalizer
    DEFAULTS = {
      diacritics: true, tatweel: true, alef: true, ta_marbuta: true, alef_maqsura: true, hamza: true,
      persian: true, digits: true, punctuation: true, lowercase: true, spaces: true, article: nil, keep_al: []
    }.freeze
    WORDS = /[\p{L}\p{M}]+/.freeze
    SYMBOLS = /[^\p{L}\p{M}\p{N}#{Letters::SPACE}]/.freeze
    SPACES = /[#{Letters::SPACE}]+/.freeze

    module_function

    def options(given)
      unknown = given.keys - DEFAULTS.keys
      raise ArgumentError, "unknown option: #{unknown.join(', ')}" unless unknown.empty?

      DEFAULTS.merge(given)
    end

    def call(text, opt, article)
      s = Letters.text(text)
      s = s.gsub(Letters::DIACRITICS, "") if opt[:diacritics]
      s = s.delete("ـ") if opt[:tatweel]
      s = strip_article(s, opt[:keep_al]) if article
      s = s.tr("أإآٱ", "ا") if opt[:alef]
      s = s.tr("ة", "ه") if opt[:ta_marbuta]
      s = s.tr("ى", "ي") if opt[:alef_maqsura]
      s = s.tr("ؤئ", "وي") if opt[:hamza]
      s = s.tr("\u06A9\u06AF\u06CC\u06CD\u06D0", "ككييي") if opt[:persian]
      s = western_digits(s) if opt[:digits]
      s = s.downcase if opt[:lowercase]
      s = s.gsub(SYMBOLS, " ") if opt[:punctuation]
      s = squeeze(s) if opt[:spaces]
      s
    end

    def squeeze(s)
      s.gsub(SPACES, " ").delete_prefix(" ").delete_suffix(" ")
    end

    def western_digits(s)
      s.tr(Letters::ARABIC_DIGITS + Letters::PERSIAN_DIGITS, Letters::WESTERN_DIGITS * 2)
    end

    # توحيد خفيف لمقارنة الكلمات بقائمة KEEP_AL
    def light(s)
      s.tr("أإآٱةى", "ااااهي")
    end

    # يحذف "ال" لما تكون أداة تعريف فعلاً: "ألمانيا" و"المانيا" ما نلمسهم
    def strip_article(s, extra)
      return s unless s.include?("ال")

      s.gsub(WORDS) { |word| article?(word, extra) ? word[2..-1] : word }
    end

    def article?(word, extra)
      return false unless word.start_with?("ال")

      bare = light(word).gsub(/\p{M}/, "")
      bare.length >= 4 && !Letters::KEEP_AL.include?(bare) && extra.none? { |w| light(w) == bare }
    end
  end
  private_constant :Normalizer

  module_function

  # Unifies the different ways of writing the same Arabic text, so that "أحْمَد" and "احمد" become equal.
  #
  # Every step is on by default and can be turned off, except +article+ (removing "ال"), which is off:
  # diacritics, tatweel, alef, ta_marbuta, alef_maqsura, hamza, persian, digits, punctuation, lowercase, spaces.
  # +keep_al+ is a list of extra words that start with "ال" as part of the word itself.
  #
  #   ArabicMatch.normalize("أَحْمَد")                      # => "احمد"
  #   ArabicMatch.normalize("مدرسة", ta_marbuta: false) # => "مدرسة"
  def normalize(text, **options)
    opt = Normalizer.options(options)
    Normalizer.call(text, opt, opt[:article])
  end

  # Removes only the diacritics.
  def remove_diacritics(text)
    Letters.text(text).gsub(Letters::DIACRITICS, "")
  end

  # Removes only the elongation: "مـــرحبا" becomes "مرحبا".
  def remove_tatweel(text)
    Letters.text(text).delete("ـ")
  end

  # Converts Arabic and Persian digits to Western ones: "٢٠٢٦" becomes "2026".
  def normalize_digits(text)
    Normalizer.western_digits(Letters.text(text)).gsub(/(?<=[0-9])[٫٬](?=[0-9])/, "٫" => ".", "٬" => ",")
  end

  # Converts Western digits to Arabic ones: "2026" becomes "٢٠٢٦".
  #
  # +persian+ uses Persian digits, and +separators+ also converts the decimal and thousands separators.
  def to_arabic_digits(text, persian: false, separators: false)
    s = Letters.text(text).tr(Letters::WESTERN_DIGITS, persian ? Letters::PERSIAN_DIGITS : Letters::ARABIC_DIGITS)
    separators ? s.gsub(/(?<=[٠-٩۰-۹])[.,](?=[٠-٩۰-۹])/, "." => "٫", "," => "٬") : s
  end

  # Whether the text contains Arabic letters.
  def arabic?(text)
    /[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]/.match?(Letters.text(text))
  end

  # Repairs text that was typed with the wrong keyboard layout: "hgvdhq" becomes "الرياض".
  #
  # +to+ is the language that was meant, +:arabic+ or +:english+. By default it is worked out from the text.
  def fix_keyboard(text, to: nil)
    raise ArgumentError, "to must be :arabic or :english" unless [nil, :arabic, :english].include?(to)

    s = Letters.text(text)
    to ||= Letters.arabic?(s) && !Letters.latin?(s) ? :english : :arabic
    if to == :arabic
      s.gsub(/./m) { |c| Letters::ENGLISH_TO_ARABIC[c] || Letters::ENGLISH_TO_ARABIC[c.downcase] || c }
    else
      s.gsub(/ل[اأإآ]|./m) { |c| Letters::ARABIC_TO_ENGLISH[c] || c }
    end
  end
end
