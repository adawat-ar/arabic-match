# frozen_string_literal: true

module ArabicMatch
  # المسافة بين نصين
  module EditDistance
    HAMZA = "ء".ord

    module_function

    # إذا المسافة أكيد بتتعدّى limit نوقف بدري ونرجّع ما لا نهاية
    def call(a, b, names, weighted, limit = Float::INFINITY)
      x = a.codepoints
      y = b.codepoints
      hard = names ? 10 : 1
      typing = weighted && !names # أخطاء الكتابة السريعة: حرف مكرر، أو حرفين متبادلين. الأسماء ما نتساهل فيها
      wx = costs(x, hard, weighted, typing)
      wy = costs(y, hard, weighted, typing)
      size = y.length

      before = nil
      prev = [0]
      wy.each { |w| prev << (prev.last + w) }
      low = 0
      i = 0
      while i < x.length
        c = x[i]
        w = wx[i]
        left = row_min = prev[0] + w
        cur = [left]
        j = 0
        while j < size
          d = prev[j]
          o = y[j]
          if c != o
            d += weighted && Letters::CONFUSABLE_KEYS[(c << 16) | o] ? 0.5 : hard
            if typing && i.positive? && j.positive? && c == y[j - 1] && o == x[i - 1]
              swap = before[j - 1] + 1
              d = swap if swap < d
            end
          end
          up = prev[j + 1] + w
          d = up if up < d
          left += wy[j]
          d = left if left < d
          cur << d
          left = d
          row_min = d if d < row_min
          j += 1
        end
        return Float::INFINITY if row_min > limit && low > limit

        low = row_min
        before = prev
        prev = cur
        i += 1
      end
      prev[size]
    end

    # تكلفة زيادة أو نقص الحرف: الهمزة ناس كثير ما يكتبونها (سما = سماء)
    def costs(s, hard, weighted, typing)
      s.each_with_index.map do |c, i|
        (weighted && c == HAMZA) || (typing && i.positive? && c == s[i - 1]) ? 0.5 : hard
      end
    end
  end
  private_constant :EditDistance

  module_function

  # Whether two letters are often mixed up, such as "ض" and "ظ".
  def confusable?(a, b)
    Letters::CONFUSABLE.key?([a.ord, b.ord])
  end

  # Counts the edits between two texts.
  #
  # With +confusable+, a similar letter, a missing "ء" or a doubled letter counts as half a mistake, and swapping
  # two neighbors counts as one. With +names+, any change other than a similar letter or "ء" counts as 10.
  def distance(a, b, confusable: false, names: false)
    EditDistance.call(Letters.text(a), Letters.text(b), names, names || confusable)
  end

  # How alike two texts are after normalization, from 0 to 1. Takes the options of +normalize+.
  def similarity(a, b, **options)
    opt = Normalizer.options(options)
    article = opt[:article].nil? ? true : opt[:article]
    x, y = [a, b].map { |s| Normalizer.call(s, opt, article).delete(" ") }
    length = [x.length, y.length].max
    length.zero? ? 1.0 : 1.0 - distance(x, y, confusable: true).to_f / length
  end
end
