# frozen_string_literal: true

require_relative "arabic_match/version"
require_relative "arabic_match/letters"
require_relative "arabic_match/normalize"
require_relative "arabic_match/distance"
require_relative "arabic_match/names"
require_relative "arabic_match/matcher"
require_relative "arabic_match/highlight"

# Arabic text normalization and fuzzy matching.
#
# Gives the same results as the JavaScript library arabic-match:
# https://github.com/adawat-ar/arabic-match
#
#   ArabicMatch.match?("مكه", "مكة")                       # => true
#   ArabicMatch.find_best("الرايض", ["الرياض", "جدة"]).value # => "الرياض"
#   ArabicMatch.match?("Mohammed", "محمد", names: true)     # => true
module ArabicMatch
end
