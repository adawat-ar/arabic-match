#![doc = include_str!("../README.md")]
#![forbid(unsafe_code)]
#![warn(missing_docs)]

mod highlight;
mod letters;
mod matcher;
mod names;
mod normalize;

pub use highlight::{highlight, highlight_html, highlight_html_with, highlight_with, HighlightOptions, Part};
pub use letters::are_confusable;
pub use matcher::{
    default_tolerance, distance, find_best, find_best_with, is_match, is_match_with, search, search_with, similarity,
    similarity_with, Candidate, DistanceMode, Item, Match, MatchOptions, Via,
};
pub use names::{is_same_name, translit_distance};
pub use normalize::{
    fix_keyboard, fix_keyboard_to, is_arabic, normalize, normalize_digits, normalize_with, remove_diacritics,
    remove_tatweel, to_arabic_digits, to_arabic_digits_with, DigitOptions, Language, NormalizeOptions,
};
