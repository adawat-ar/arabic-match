# frozen_string_literal: true

require "json"
require "minitest/autorun"
require_relative "../lib/arabic_match"

# كل استدعاء في اختبارات جافاسكربت انسجل مع نتيجته في dart/test/vectors.json،
# وهنا نتأكد إن نسخة روبي تطلع نفس النتيجة بالضبط.
class ParityTest < Minitest::Test
  A = ArabicMatch
  NORMALIZE = %w[diacritics tatweel alef taMarbuta alefMaqsura hamza persian digits punctuation lowercase spaces
                 article keepAl].freeze
  MATCH = %w[names tolerance ignoreAlone allowTies keyboard prefixes conjunctions].freeze

  def pick(options, keys)
    (options || {}).slice(*keys).to_h { |k, v| [k.gsub(/[A-Z]/) { |c| "_#{c.downcase}" }.to_sym, v] }
  end

  def matching(options)
    pick(options, MATCH).merge(normalize: pick(options && options["normalizeOptions"], NORMALIZE))
  end

  def number(value)
    value.is_a?(Float) && value.finite? ? value.round(12) : value
  end

  def show(match)
    match && [match.value, match.index, number(match.score.to_f), match.via&.to_s]
  end

  def call(name, args)
    a, b, o = args
    by = ->(x) { x.is_a?(Hash) ? x["value"] : x }
    aliases = ->(x) { x.is_a?(Hash) ? x["aliases"] : nil }
    case name
    when "normalize" then A.normalize(a, **pick(b, NORMALIZE))
    when "removeDiacritics" then A.remove_diacritics(a)
    when "removeTatweel" then A.remove_tatweel(a)
    when "normalizeDigits" then A.normalize_digits(a)
    when "toArabicDigits" then A.to_arabic_digits(a, **pick(b, %w[persian separators]))
    when "isArabic" then A.arabic?(a)
    when "fixKeyboard" then A.fix_keyboard(a, to: { "ar" => :arabic, "en" => :english }[b && b["to"]])
    when "areConfusable" then A.confusable?(a, b)
    when "distance" then A.distance(a, b, **pick(o, %w[confusable names])).to_f
    when "similarity" then A.similarity(a, b, **pick(o, NORMALIZE))
    when "translitDistance" then A.translit_distance(a, b)
    when "isSameName" then A.same_name?(a, b, **pick(o, %w[threshold]))
    when "isMatch" then A.match?(a, b, **matching(o))
    when "findBest" then show(A.find_best(a, b, aliases: aliases, **matching(o), &by))
    when "search" then A.search(a, b, aliases: aliases, limit: o && o["limit"], **matching(o), &by).map { |m| show(m) }
    when "highlight" then A.highlight(a, b, **pick(o, %w[fuzzy]), **matching(o)).map(&:to_a)
    when "highlightHTML" then A.highlight_html(a, b, **pick(o, %w[tag fuzzy]), **matching(o))
    else raise name
    end
  end

  def expected(value)
    case value
    when Array then value.map { |v| expected(v) }
    when Hash
      return value.values_at("text", "match") if value.key?("text")

      [value["value"], value["index"], number(value["score"].to_f), value["via"]]
    when Integer then value.to_f
    when "Infinity" then Float::INFINITY
    else number(value)
    end
  end

  def test_same_results_as_javascript
    vectors = JSON.parse(File.read(ENV["VECTORS"] || File.expand_path("../../dart/test/vectors.json", __dir__)))
    assert_operator vectors.length, :>, 2000
    different = vectors.reject do |name, args, want|
      number(call(name, args)) == expected(want)
    end
    different.first(5).each do |name, args, want|
      puts "#{name} #{args.inspect}", "  want #{expected(want).inspect}", "   got #{call(name, args).inspect}"
    end
    puts "#{vectors.length} cases, #{different.length} different"
    assert_empty different.first(1)
  end

  def test_bad_input
    assert_equal "", A.normalize(nil)
    assert_nil A.find_best(nil, ["الرياض"])
    refute A.match?("abc\xFF", "الرياض")
    assert_equal "احمد", A.normalize("أحمد".encode("UTF-16LE"))
    assert_equal "احمد", A.normalize("أحمد".b)
    assert_raises(ArgumentError) { A.match?("a", "b", nams: true) }
    assert_raises(ArgumentError) { A.normalize("a", alif: false) }
  end
end
