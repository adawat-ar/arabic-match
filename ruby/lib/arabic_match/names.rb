# frozen_string_literal: true

module ArabicMatch
  # مطابقة الأسماء بين الكتابة العربية واللاتينية: محمد = Mohammed = Muhammad = Mo7amed
  #
  # نحوّل الاسمين لوحدات صوتية، ونحسب أقل تكلفة لمطابقتها حرف بحرف.
  # الحركات القصيرة ما تنكتب بالعربي، فحرف علة قصير في الاسم اللاتيني ما يُحسب خطأ.
  # أما الحرف الطويل (ا و ي) والتاء المربوطة فلازم يقابلها حرف علة مناسب، عشان حسن ≠ حسين ومنير ≠ منيرة.
  module Names
    SAME = 0.6

    # الحرف اللاتيني (أو الرقم في العربيزي) ← الحروف العربية اللي ممكن يمثّلها
    CONSONANTS = {
      "b" => "ب", "p" => "ب", "t" => "تطة", "th" => "ثذظت", "j" => "ج", "dj" => "ج", "g" => "جقغك", "h" => "حهة",
      "kh" => "خ", "d" => "دض", "dh" => "ذضظ", "r" => "ر", "z" => "زذظ", "s" => "سصث", "sh" => "ش", "ch" => "ش",
      "gh" => "غ", "f" => "ف", "v" => "ف", "ph" => "ف", "q" => "قك", "k" => "كق", "c" => "كقس", "l" => "ل",
      "m" => "م", "n" => "ن", "w" => "و", "y" => "ي",
      "2" => "ء", "3" => "ع", "5" => "خ", "6" => "ط", "7" => "ح", "8" => "ق", "9" => "ص"
    }.freeze
    VOWELS = {
      "a" => "a", "e" => "i", "i" => "i", "o" => "u", "u" => "u",
      "aa" => "a", "ee" => "i", "ii" => "i", "ei" => "i", "ai" => "i", "ay" => "i", "ie" => "i", "ey" => "i",
      "oo" => "u", "ou" => "u", "uu" => "u", "oe" => "u"
    }.freeze
    DIPHTHONGS = %w[ai ei ay ey ie oe].freeze
    DIGRAPHS = %w[kh gh sh th dh].freeze

    SUN_LETTERS = "تثدذرزسشصضطظلن"
    # "ال" التعريف، حتى داخل الأسماء المركّبة: عبدالرحمن ، أبوبكر
    COMPOUND = /\A(عبد|[اأ]بو|[اأ]بي|[اأ]م|)ال(?=..)/.freeze

    # drop: تكلفة حذفه إذا ما يقابله شي في الاسم الثاني
    # strong_u: "ou" في آخر الكلمة ما تقابل "ع": Masoud ≠ مسعد
    # weak_e: "e" بعد "a" كسرة مو ياء: Salem ≠ سليم. إلا إذا لصقت فيها: Ismael = إسماعيل
    # servant: أسماء "عبد": Abdou Khalik = عبد الخالق ، وما فيها لبس بين Hakem وحكيم
    Unit = Struct.new(:text, :kind, :drop, :servant, :strong_u, :weak_e)

    module_function

    def distance(latin, arabic)
      units = arabic_units(arabic)
      words = latin_words(latin)
      [false, true].product([false, true]).map { |split, apart| align(latin_units(words, split, apart), units) }.min
    end

    def latin_words(text)
      text.downcase.tr("’", "'").split(/[^a-z0-9']/).map { |word| word.squeeze("y") } # Sayyid ← Sayid
    end

    def latin_units(words, split, apart)
      words.flat_map { |word| latin_word(word, split, apart) }.each_with_object([]) do |u, units|
        # Abdur Rahman ← Abdurahman
        units << u unless units.last&.text == u.text && CONSONANTS.key?(u.text)
      end
    end

    # split: نقرأ "ai" حرفين (Ismail) ، apart: نقرأ "sh" حرفين (Ishaq = إسحاق)
    def latin_word(word, split, apart)
      units = []
      i = 0
      while i < word.length
        u = word[i, 2]
        u = u[0] if !(CONSONANTS.key?(u) || VOWELS.key?(u)) || (apart && DIGRAPHS.include?(u))
        i += u.length
        if split && DIPHTHONGS.include?(u)
          # Ismail: "ai" ممكن تكون حرفين (ا ، ي). وحرف منها ما يقابله شي: Hussein ≠ حسن
          units << Unit.new(u[0], :vowel, 0.5) << Unit.new(u[1] == "y" ? "i" : u[1], :vowel, 0.5)
        elsif CONSONANTS.key?(u)
          units << Unit.new(u, :consonant, 1) unless units.last&.text == u # mm ← m
        elsif VOWELS.key?(u)
          units << Unit.new(u, :vowel, u.length == 1 ? 0 : 1)
        else
          units << Unit.new(u, u == "'" ? :glottal : :other, u == "'" ? 0 : 1)
        end
      end
      mark_written(units)
      units
    end

    # حرف العلة القصير عادةً ما ينكتب بالعربي، فإذا ما لقى مقابل ما نحسبه خطأ. نستثني الأماكن اللي لازم ينكتب فيها:
    # - أول الكلمة: Ahmed ≠ الحميد ، وآخرها: Maliki ≠ الملك
    # - "u" في آخر مقطع: Mahmud ≠ محمد. إلا إذا قبلها "u": Yusuf = يوسف
    # - "a" بعد "iy" أو "i" في أول الكلمة: Ziyad ≠ زيد
    # - "i" قبل "a" في آخرها: Nadia ≠ ندى
    def mark_written(units)
      last = units.length - 1
      vowels = units.each_index.select { |i| units[i].kind == :vowel }
      earlier = vowels.length > 1 ? units[vowels[-2]].text : nil
      units.each_with_index do |x, i|
        u = x.text
        before = i.positive? ? units[i - 1].text : nil
        closing = i == vowels.last && i == last - 1 # حرف العلة الأخير في الكلمة وبعده حرف واحد
        is_u = VOWELS[u] == "u"
        if x.kind == :vowel && x.drop.zero?
          first = vowels.first
          inside = u == "a" && i > 1 && i < last
          written = i.zero? ||
                    (i == last && u != "e" && !(before == "h" && u == "a")) || # Taha = طه
                    (is_u && closing && earlier && VOWELS[earlier] != "u") ||
                    (inside && before == "y" && [i, i - 2].include?(first)) || # Zyad ، Ziyad
                    (inside && before == "i" && first == i - 1) || # Ziad
                    (u == "i" && i == last - 1 && units[last].text == "a")
          x.drop = 0.7 if written
        end
        x.drop = 0.5 if u == "h" && i == last # Fatimah
        x.drop = 0.3 if u == "w" && i < last && VOWELS[units[i + 1].text] == "u" # Dawood = داود
        x.strong_u = is_u && closing && i > 1
        x.weak_e = u == "e" && closing && earlier == "a" && before != "a"
      end
    end

    def arabic_units(text)
      s = text.gsub(/[ـ\u06DD\u06DE\u06E9]|#{Letters::DIACRITICS}/, "")
      all = []
      previous = nil
      s.split(/[^\u0621-\u064A]+/).each do |word|
        next if word.empty?

        start = 0
        servant = false
        if (match = COMPOUND.match(word))
          head = match[1]
          servant = (head.empty? ? previous : head) == "عبد"
          head.each_char { |c| all << arabic_unit(c, all.empty?, false, false, false) }
          all << Unit.new("ا", :article_alef, 0) << Unit.new("ل", :article_lam, 0, servant)
          start = match[0].length
        end
        rest = word[start..-1]
        from = all.length
        rest.each_char.with_index do |c, i|
          all << arabic_unit(c, i.zero?, i == rest.length - 1, start.positive?, servant)
        end
        # حرف علة لاتيني واحد يغطي الحرفين: Adel = عادل ، Isa = عيسى. بس Ali ≠ عالي
        all[from].drop = 0.3 if /\A[عءأإآ][اوي]/.match?(rest) && !(rest[1] == "ا" && rest.end_with?("ي"))
        previous = word
      end
      # الحرف المكرر يصير واحد (الله ، محمّد بعد حذف الشدة)
      units = all.each_with_index.reject do |u, i|
        i.positive? && all[i - 1].text == u.text && all[i - 1].kind != :article_lam &&
          u.kind != :long && u.kind != :article_lam
      end.map(&:first)
      # لام "ال" تختفي قبل الحروف الشمسية بس: Abdurrahman ، Ash-Shehri. أما Ahmed ≠ الحميد
      units.each_with_index do |u, i|
        next if u.kind != :article_lam || u.servant

        following = units[i + 1]
        u.drop = 1 unless following && SUN_LETTERS.include?(following.text)
      end
      units
    end

    def arabic_unit(c, first, last, after_al, servant)
      if "عءأإآئؤ".include?(c) || (c == "ا" && first && !after_al)
        Unit.new(c, :glottal, first ? 0.7 : 0.3, servant) # علي ≠ عالي ، بس Ismail = إسماعيل
      elsif "اىوي".include?(c)
        Unit.new(c, :long, 1, servant)
      elsif c == "ة"
        Unit.new(c, :ta_marbuta, 1, servant)
      else
        Unit.new(c, :consonant, c == "ه" && last ? 0.5 : 1, servant)
      end
    end

    def substitute(latin, arabic)
      same =
        case latin.kind
        when :consonant then CONSONANTS[latin.text].include?(arabic.text)
        when :glottal then arabic.kind == :glottal
        when :vowel
          v = VOWELS[latin.text]
          case arabic.kind
          when :glottal
            return 0.7 if latin.strong_u && arabic.text != "ؤ"

            true
          when :article_alef then true
          when :long
            case arabic.text
            when "ي"
              return 0.7 if latin.weak_e && !arabic.servant

              v == "i"
            when "و" then v == "u"
            else v == "a"
            end
          else
            # الهاء في آخر الكلمة: Fatima = فاطمه ، Abdulla = عبدالله
            (arabic.kind == :ta_marbuta || (arabic.text == "ه" && arabic.drop == 0.5)) &&
              (v == "a" || latin.text == "e")
          end
        end
      same ? 0 : 1
    end

    def align(latin, arabic)
      return Float::INFINITY if latin.empty? || arabic.empty?

      prev = [0]
      arabic.each_with_index do |a, j|
        d = prev[j] + a.drop
        # "ال" كلها ممكن ما تنكتب باللاتيني: Qahtani = القحطاني
        d = prev[j - 1] if a.kind == :article_lam && prev[j - 1] < d
        prev << d
      end
      latin.each do |l|
        cur = [prev[0] + l.drop]
        arabic.each_with_index do |a, j|
          d = prev[j] + substitute(l, a)
          up = prev[j + 1] + l.drop
          d = up if up < d
          left = cur[j] + a.drop
          d = left if left < d
          d = cur[j - 1] if a.kind == :article_lam && cur[j - 1] < d
          cur << d
        end
        prev = cur
      end
      (prev.last * 10 + 0.5).floor / 10.0
    end
  end
  private_constant :Names

  module_function

  # How far a name in Latin letters is from a name in Arabic letters. 0 means the same name.
  def translit_distance(latin, arabic)
    Names.distance(Letters.text(latin), Letters.text(arabic))
  end

  # Whether a Latin spelling and an Arabic name are the same: "Mohammed" and "محمد".
  def same_name?(latin, arabic, threshold: Names::SAME)
    translit_distance(latin, arabic) <= threshold
  end
end
