# frozen_string_literal: true

module ArabicMatch
  # One result.
  #
  # value:: the text of the item
  # item:: the original item
  # index:: the position of the item in the list
  # score:: 0 is an exact match, and lower is better
  # via:: how the match was found: nil, :prefix, :keyboard or :transliteration
  Match = Struct.new(:value, :item, :index, :score, :via) do
    # Whether the texts are equal after normalization.
    def exact?
      score.zero?
    end
  end

  # يجهّز الإجابة مرة وحدة، ويعطي درجة كل عنصر في القائمة
  class Matcher
    NONE = Float::INFINITY
    # اللي يغطي جزء صغير من الإجابة ينزل تحت اللي يطابقها كاملة مع خطأ إملائي
    PART_PENALTY = 4.5
    DEFAULTS = {
      names: false, tolerance: nil, ignore_alone: [], allow_ties: false, keyboard: true,
      prefixes: nil, conjunctions: false, normalize: {}
    }.freeze
    # حروف قبل "ال": بالرياض، والرياض، للمدرسة
    PREFIX = /(^|\s)(?:[وفبك]ال|لل)(?=\S{3,})/.freeze
    CONJUNCTION = /(^|\s)[وبلف](?=\S{3,})/.freeze

    # rank: نرتّب عليه
    Hit = Struct.new(:match, :rank, :gap)
    Variant = Struct.new(:text, :penalty, :via, :compact, :tokens)

    attr_reader :base

    def initialize(query, options)
      unknown = options.keys - DEFAULTS.keys
      raise ArgumentError, "unknown option: #{unknown.join(', ')}" unless unknown.empty?

      @options = DEFAULTS.merge(options)
      @names = @options[:names]
      @normalize = Normalizer.options(@options[:normalize])
      @tolerance = tolerance(@options[:tolerance])
      @query = Letters.text(query)
      @latin = Letters.latin?(@query) && !Letters.arabic?(@query)
      @arabic = Letters.arabic?(@query) && !Letters.latin?(@query)
      @base = norm(@query)
      @variants = []
      build_variants
    end

    def norm(text, article: true)
      article &&= @normalize[:article].nil? ? true : @normalize[:article]
      Normalizer.call(text, @normalize, article)
    end

    def hits(items, by, aliases, searching)
      items.each_with_index.filter_map do |item, index|
        text = by ? by.call(item) : item
        texts = [text, *(aliases ? aliases.call(item) : nil)].map { |t| Letters.text(t) }.reject(&:empty?)
        d, rank, via, gap = score(texts, searching)
        Hit.new(Match.new(text, item, index, d, via), rank, gap) if d < NONE
      end
    end

    def find_best(items, by, aliases)
      return if @base.length < 2

      hits = hits(items, by, aliases, false)
      best = hits.min_by.with_index { |hit, i| [hit.rank, i] }
      return unless best
      return best.match if best.match.exact?
      return if @options[:ignore_alone].any? { |word| norm(word) == @base }
      return if !@options[:allow_ties] && hits.any? { |hit| !hit.equal?(best) && hit.match.score == best.match.score }

      best.match
    end

    def search(items, by, aliases)
      return [] if @base.empty?

      # عند التساوي: الأقرب في الطول
      hits(items, by, aliases, true).sort_by { |hit| [hit.rank, hit.gap, hit.match.index] }.map(&:match)
    end

    private

    def tolerance(given)
      case given
      when nil then ->(length) { length <= 3 ? 0 : (length <= 6 ? 1 : 2) }
      when Numeric then ->(_) { given }
      else given
      end
    end

    def build_variants
      @variants << variant(@base, 0, nil)
      add(norm(@query, article: false), 0, nil) # نقارن كمان مع "ال" (المانيا = ألمانيا)
      @length = @variants.last.text.length
      if @options[:prefixes].nil? ? !@names : @options[:prefixes]
        add(@base.gsub(PREFIX, "\\1"), 1, :prefix)
        # و ب ل ف بدون "ال": مطفية افتراضياً لأنها غالباً من أصل الكلمة (وردة، وزير، بحر)
        add(@base.gsub(CONJUNCTION, "\\1"), 1, :prefix) if @options[:conjunctions]
      end
      add(norm(ArabicMatch.fix_keyboard(@query)), 1, :keyboard) if @options[:keyboard] && (@latin || @arabic)
    end

    def add(text, penalty, via)
      return if text.length < 2 || @variants.any? { |v| v.text == text }

      @variants << variant(text, penalty, via)
    end

    def variant(text, penalty, via)
      Variant.new(text, penalty, via, compact(text), text.split(" ").select { |t| t.length >= 3 })
    end

    def score(texts, searching)
      best = [NONE, NONE, nil]
      gap = NONE
      keys = texts.map { |t| norm(t) } | texts.map { |t| norm(t, article: false) }
      keys.each do |key|
        difference = (key.length - @length).abs
        gap = difference if difference < gap
        @variants.each do |v|
          d, part = pair(v, key, searching)
          # بداية الكلمة تكفي في البحث
          d = 2 if searching && d == NONE && !v.text.empty? && key.start_with?(v.text)
          d += v.penalty
          rank = part ? d + PART_PENALTY : d
          best = [d, rank, v.via] if rank < best[1]
        end
      end
      if @names
        d = transliterated(texts)
        best = [d, d, :transliteration] if d < best[1]
      end
      best << gap
    end

    # درجة المطابقة (الأقل أفضل)، وهل العنصر يغطي جزء صغير من الإجابة:
    # 0 تطابق كامل، 1 الاسم موجود داخل الإجابة، 2 الإجابة جزء من الاسم،
    # 3+ تطابق مع أخطاء إملائية (الحرف الشبيه = نص خطأ)، NONE ما فيه تطابق
    def pair(v, m, searching)
      n = v.text
      return 0 if n == m

      mc = compact(m)
      return 0 if v.compact == mc

      part = mc.length < v.compact.length * 0.6 # "الأمير سلطان" من "مطار الأمير سلطان بن عبدالعزيز"
      # وضع الأسماء: الاسم لازم يكون كلمة كاملة، مو جزء من كلمة
      inside = @names ? m.length >= 3 && word?(n, m) : m.length >= 4 && n.include?(m)
      return [1, part] if inside || (m.length >= 3 && v.tokens.include?(m))
      return 2 if n.length >= 4 && word?(m, n)

      best = v.compact.length >= 3 && mc.length >= 3 ? near(v.compact, mc, searching) : NONE
      from_token = false
      if m.length >= 3
        v.tokens.each do |t|
          next if t == n

          d = near(t, m, false)
          best, from_token = d, true if d < best
        end
      end
      [best, from_token && part]
    end

    # loose: في البحث نمشي على الكلمة الأطول، عشان "قال" تلقى "قيال"
    def near(a, b, loose)
      la = core_length(a)
      lb = core_length(b)
      shortest = la < lb ? la : lb
      if @names
        limit = shortest <= 6 ? 0.5 : 1 # حرف شبيه واحد أو همزة للأسماء القصيرة، واثنين للطويلة، وما فيه غيرها
      else
        limits = [@tolerance.call(la), @tolerance.call(lb)]
        limit = loose ? limits.max : limits.min
        limit = 0.5 if limit.zero? && shortest >= 3 # الكلمات القصيرة تقبل حرف شبيه واحد بس
      end
      return NONE if (a.length - b.length).abs * 0.5 > limit # فرق الطول لحاله يتعدّى المسموح

      d = EditDistance.call(a, b, @names, true, limit)
      d <= limit ? 3 + d : NONE
    end

    # اسم لاتيني مقابل اسم عربي (أو العكس): Mohammed = محمد
    def transliterated(texts)
      distances = texts.map do |text|
        arabic = Letters.arabic?(text)
        latin = Letters.latin?(text)
        if @latin && arabic && !latin then Names.distance(@query, text)
        elsif @arabic && latin && !arabic then Names.distance(text, @query)
        else NONE
        end
      end
      best = distances.min || NONE
      best <= Names::SAME ? 3 + best : NONE
    end

    # الأسماء المركّبة: عبدالرحمن = عبد الرحمن ، ابومحمد = أبو محمد
    def compact(text)
      s = text.delete(" ")
      s.include?("ال") ? s.gsub(/(عبد|ابو|ابي|ام)ال/, "\\1") : s
    end

    # الطول يُحسب بدون "ال" عشان "الليل" و"الخيل" ما يتطابقون بسببها
    def core_length(s)
      s.include?("ال") ? s.gsub(/(^|\s)ال(?=\S{2})/, "\\1").length : s.length
    end

    def word?(text, word)
      text.include?(word) && " #{text} ".include?(" #{word} ")
    end
  end
  private_constant :Matcher

  module_function

  # Whether two texts are the same, allowing for spelling mistakes.
  #
  # Options, also taken by +find_best+ and +search+:
  #
  # names:: a strict mode for people's names, which accepts Latin spellings but rejects similar names
  # tolerance:: the number of mistakes allowed, as a number or as a proc that takes the word length
  # ignore_alone:: generic words, such as "مدينة", that +find_best+ does not accept on their own
  # allow_ties:: let +find_best+ return a result when two items match equally well
  # keyboard:: also try the query as if it was typed with the wrong keyboard layout (on by default)
  # prefixes:: also try the query without letters before "ال": "بالرياض" (on by default, except with +names+)
  # conjunctions:: also try the query without a leading و ب ل ف
  # normalize:: a hash with the options of +normalize+
  def match?(a, b, **options)
    !find_best(a, [b], **options).nil?
  end

  # Returns the closest item in a list as a +Match+, or nil when nothing is close enough
  # or two items match equally well.
  #
  # The block returns the text of an item, and +aliases+ is a proc that returns its other names.
  #
  #   ArabicMatch.find_best("جده", cities) { |city| city.name }
  def find_best(query, items, aliases: nil, **options, &by)
    Matcher.new(query, options).find_best(items, by, aliases)
  end

  # Filters a list by a query, and returns the matches from the closest to the furthest.
  #
  # Takes the same block and options as +find_best+.
  def search(query, items, aliases: nil, limit: nil, **options, &by)
    results = Matcher.new(query, options).search(items, by, aliases)
    limit ? results.first(limit) : results
  end
end
