# frozen_string_literal: true

require_relative "lib/arabic_match/version"

Gem::Specification.new do |spec|
  spec.name = "arabic-match"
  spec.version = ArabicMatch::VERSION
  spec.authors = ["Saad Alshamrani"]
  spec.summary = "Arabic text normalization, fuzzy matching and search."
  spec.description = "Match Arabic text whatever way it was written: hamza, diacritics, spelling mistakes, " \
                     "the wrong keyboard layout, and names in Latin letters."
  spec.homepage = "https://github.com/adawat-ar/arabic-match"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 2.7"

  spec.metadata = {
    "homepage_uri" => spec.homepage,
    "source_code_uri" => "#{spec.homepage}/tree/main/ruby",
    "changelog_uri" => "#{spec.homepage}/blob/main/CHANGELOG.md",
    "bug_tracker_uri" => "#{spec.homepage}/issues",
    "rubygems_mfa_required" => "true"
  }
  spec.files = Dir["lib/**/*.rb"] + %w[LICENSE README.md]
end
