# frozen_string_literal: true

module ArabicMatch
  # A piece of a highlighted text. +text+ is exactly as in the original.
  HighlightPart = Struct.new(:text, :match) do
    alias_method :match?, :match
  end

  # تظليل الكلمة داخل النص
  module Highlighter
    WORDS = /[\p{L}\p{M}\p{N}]+/.freeze
    CHAR_OPTIONS = Normalizer::DEFAULTS.merge(punctuation: false, spaces: false).freeze
    HTML = { "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", '"' => "&quot;", "'" => "&#39;" }.freeze

    module_function

    # تطبيع كل حرف لحاله (بدون حذف "ال" ولا الرموز) عشان نقدر نرجع لمكانه في النص الأصلي
    def char_keys(s)
      seen = Hash.new { |h, c| h[c] = Normalizer.call(c, CHAR_OPTIONS, false) }
      s.each_char.map { |c| seen[c] }
    end

    def spans(src, keys, query, needle, fuzzy, options)
      flat = keys.join
      place = keys.each_with_index.flat_map { |key, i| [i] * key.length }
      # 1) تطابق مباشر بعد التطبيع
      exact = []
      at = flat.index(needle)
      while at
        exact << [place[at], place[at + needle.length - 1] + 1]
        at = flat.index(needle, at + 1)
      end
      return exact unless fuzzy

      # 2) تطابق تقريبي كلمة بكلمة (أخطاء إملائية، حروف متشابهة، بالرياض...)
      words = []
      src.scan(WORDS) { words << Regexp.last_match.offset(0) }
      near = words.each_cons(needle.count(" ") + 1).map { |group| [group.first[0], group.last[1]] }.select do |a, b|
        # إذا فيها تطابق مباشر نكتفي فيه
        exact.none? { |from, to| from < b && to > a } && ArabicMatch.match?(src[a...b], query, **options, keyboard: false)
      end
      exact + near
    end

    # نمدّ نهاية كل جزء عشان تشمل الحركات اللي بعده، وندمج المتداخل
    def merge(src, keys, spans)
      spans.sort_by.with_index { |span, i| [span[0], i] }.each_with_object([]) do |(from, to), merged|
        to += 1 while to < src.length && keys[to].empty? && WORDS.match?(src[to])
        if merged.any? && from <= merged.last[1]
          merged.last[1] = [merged.last[1], to].max
        else
          merged << [from, to]
        end
      end
    end
  end
  private_constant :Highlighter

  module_function

  # Finds the query inside a text, even with diacritics or spelling mistakes, and returns the text in parts.
  # The original text is not changed.
  #
  # Turn +fuzzy+ off to reject spelling mistakes. Takes the options of +match?+.
  def highlight(text, query, fuzzy: true, **options)
    src = Letters.text(text)
    return [] if src.empty?

    needle = Normalizer.squeeze(Highlighter.char_keys(Letters.text(query)).join)
    return [HighlightPart.new(src, false)] if needle.empty?

    keys = Highlighter.char_keys(src)
    spans = Highlighter.spans(src, keys, query, needle, fuzzy, options)
    parts = []
    pos = 0
    Highlighter.merge(src, keys, spans).each do |from, to|
      parts << HighlightPart.new(src[pos...from], false) if from > pos
      parts << HighlightPart.new(src[from...to], true)
      pos = to
    end
    parts << HighlightPart.new(src[pos..-1], false) if pos < src.length
    parts
  end

  # Returns the text as escaped HTML with the match inside +<mark>+.
  def highlight_html(text, query, tag: "mark", fuzzy: true, **options)
    html = highlight(text, query, fuzzy: fuzzy, **options).map do |part|
      escaped = part.text.gsub(/[&<>"']/, Highlighter::HTML)
      part.match? ? "<#{tag}>#{escaped}</#{tag}>" : escaped
    end.join
    html.respond_to?(:html_safe) ? html.html_safe : html
  end
end
