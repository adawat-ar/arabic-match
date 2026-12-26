package arabicmatch

import (
	"strings"
	"unicode"
)

// Toggle is a setting with an automatic default.
type Toggle int

const (
	Auto Toggle = iota // the default for the function being called
	On
	Off
)

func (t Toggle) or(def bool) bool {
	if t == Auto {
		return def
	}
	return t == On
}

// NormalizeOptions turns individual normalization steps off. The zero value
// applies every step except removing the article.
type NormalizeOptions struct {
	KeepDiacritics  bool // مُحَمَّد stays as it is
	KeepTatweel     bool // مـــرحبا stays as it is
	KeepAlef        bool // أ إ آ ٱ are not unified to ا
	KeepTaMarbuta   bool // ة is not turned into ه
	KeepAlefMaqsura bool // ى is not turned into ي
	KeepHamza       bool // ؤ and ئ are not turned into و and ي
	KeepPersian     bool // ک ی گ are not turned into Arabic letters
	KeepDigits      bool // ٢٠٢٦ is not turned into 2026
	KeepPunctuation bool
	KeepCase        bool
	KeepSpaces      bool

	// Article removes the definite article "ال" from the start of words.
	// Auto means off in Normalize, and on when matching.
	Article Toggle
	// KeepAl lists extra words that start with "ال" as part of the word itself.
	KeepAl []string
}

// Normalize unifies the different ways of writing the same Arabic text, so
// that أحْمَد and احمد become equal.
func Normalize(text string, options ...NormalizeOptions) string {
	o := first(options)
	return normalize(text, &o, o.Article.or(false))
}

func first[T any](options []T) T {
	var o T
	if len(options) > 0 {
		o = options[0]
	}
	return o
}

func normalize(text string, o *NormalizeOptions, article bool) string {
	s := make([]rune, 0, len(text))
	for _, c := range text {
		if (!o.KeepDiacritics && isDiacritic(c)) || (!o.KeepTatweel && c == 'ـ') {
			continue
		}
		s = append(s, c)
	}
	if article {
		s = stripArticle(s, o.KeepAl)
	}
	out := make([]rune, 0, len(s))
	for _, c := range s {
		switch {
		case !o.KeepAlef && isAlef(c):
			c = 'ا'
		case !o.KeepTaMarbuta && c == 'ة':
			c = 'ه'
		case !o.KeepAlefMaqsura && c == 'ى':
			c = 'ي'
		case !o.KeepHamza && c == 'ؤ':
			c = 'و'
		case !o.KeepHamza && c == 'ئ':
			c = 'ي'
		case !o.KeepPersian && (c == 0x06A9 || c == 0x06AF):
			c = 'ك'
		case !o.KeepPersian && (c == 0x06CC || c == 0x06CD || c == 0x06D0):
			c = 'ي'
		case !o.KeepDigits:
			c = westernDigit(c)
		}
		if !o.KeepCase {
			if c == 'İ' { // حرفين بعد التصغير، مثل بقية اللغات
				out = append(out, 'i', 0x0307)
				continue
			}
			c = unicode.ToLower(c)
		}
		out = append(out, c)
	}
	return string(clean(out, !o.KeepPunctuation, !o.KeepSpaces))
}

func clean(s []rune, punctuation, spaces bool) []rune {
	if !punctuation && !spaces {
		return s
	}
	out := make([]rune, 0, len(s))
	for _, c := range s {
		space := isSpace(c)
		symbol := punctuation && !space && !isWord(c)
		switch {
		case spaces && (space || symbol):
			if len(out) > 0 && out[len(out)-1] != ' ' {
				out = append(out, ' ')
			}
		case symbol:
			out = append(out, ' ')
		default:
			out = append(out, c)
		}
	}
	if spaces && len(out) > 0 && out[len(out)-1] == ' ' {
		out = out[:len(out)-1]
	}
	return out
}

// يحذف "ال" لما تكون أداة تعريف فعلاً: "ألمانيا" و"المانيا" ما نلمسهم
func stripArticle(s []rune, extra []string) []rune {
	out := make([]rune, 0, len(s))
	for i := 0; i < len(s); {
		j := i
		for j < len(s) && (unicode.IsLetter(s[j]) || unicode.IsMark(s[j])) {
			j++
		}
		if j == i {
			out = append(out, s[i])
			i++
			continue
		}
		word := s[i:j]
		if isArticle(word, extra) {
			word = word[2:]
		}
		out = append(out, word...)
		i = j
	}
	return out
}

func isArticle(word []rune, extra []string) bool {
	if len(word) < 4 || word[0] != 'ا' || word[1] != 'ل' {
		return false
	}
	bare := make([]rune, 0, len(word))
	for _, c := range word {
		if !unicode.IsMark(c) {
			bare = append(bare, light(c))
		}
	}
	if len(bare) < 4 || keepAl[string(bare)] {
		return false
	}
	for _, w := range extra {
		if strings.Map(light, w) == string(bare) {
			return false
		}
	}
	return true
}

// RemoveDiacritics removes only the diacritics: مُحَمَّد becomes محمد.
func RemoveDiacritics(text string) string {
	return strings.Map(func(c rune) rune {
		if isDiacritic(c) {
			return -1
		}
		return c
	}, text)
}

// RemoveTatweel removes only the elongation: مـــرحبا becomes مرحبا.
func RemoveTatweel(text string) string { return strings.ReplaceAll(text, "ـ", "") }

// NormalizeDigits converts Arabic and Persian digits to Western ones: ٢٠٢٦ becomes 2026.
func NormalizeDigits(text string) string {
	return betweenDigits([]rune(strings.Map(westernDigit, text)), '0', '٫', '.', '٬', ',')
}

// DigitOptions controls ToArabicDigits.
type DigitOptions struct {
	Persian    bool // use Persian digits: ۲۰۲۶
	Separators bool // also convert the decimal and thousands separators between digits
}

// ToArabicDigits converts Western digits to Arabic ones: 2026 becomes ٢٠٢٦.
func ToArabicDigits(text string, options ...DigitOptions) string {
	o := first(options)
	digits := []rune(arabicDigits)
	if o.Persian {
		digits = []rune(persianDigits)
	}
	s := strings.Map(func(c rune) rune {
		if c >= '0' && c <= '9' {
			return digits[c-'0']
		}
		return c
	}, text)
	if !o.Separators {
		return s
	}
	return betweenDigits([]rune(s), digits[0], '.', '٫', ',', '٬')
}

func betweenDigits(s []rune, zero, from1, to1, from2, to2 rune) string {
	digit := func(c rune) bool { return c >= zero && c <= zero+9 }
	for i := 1; i+1 < len(s); i++ {
		if !digit(s[i-1]) || !digit(s[i+1]) {
			continue
		}
		switch s[i] {
		case from1:
			s[i] = to1
		case from2:
			s[i] = to2
		}
	}
	return string(s)
}

// IsArabic reports whether the text contains Arabic letters.
func IsArabic(text string) bool {
	return strings.ContainsFunc(text, func(c rune) bool {
		return (c >= 0x0600 && c <= 0x06FF) || (c >= 0x0750 && c <= 0x077F) || (c >= 0x08A0 && c <= 0x08FF)
	})
}

// Language is the keyboard layout that FixKeyboard converts to.
type Language int

const (
	Detect  Language = iota // decide from the text
	Arabic                  // hgvdhq becomes الرياض
	English                 // the opposite direction
)

// FixKeyboard repairs text that was typed with the wrong keyboard layout:
// hgvdhq becomes الرياض.
func FixKeyboard(text string, to ...Language) string {
	lang := first(to)
	if lang == Detect {
		lang = Arabic
		if hasArabic(text) && !hasLatin(text) {
			lang = English
		}
	}
	var sb strings.Builder
	s := []rune(text)
	for i := 0; i < len(s); i++ {
		if lang == Arabic {
			if ar, ok := enToAr[s[i]]; ok {
				sb.WriteString(ar)
			} else if ar, ok := enToAr[unicode.ToLower(s[i])]; ok && s[i] != 'İ' {
				sb.WriteString(ar)
			} else {
				sb.WriteRune(s[i])
			}
			continue
		}
		if i+1 < len(s) { // لا ، لأ ...
			if en, ok := arToEn[string(s[i:i+2])]; ok {
				sb.WriteRune(en)
				i++
				continue
			}
		}
		if en, ok := arToEn[string(s[i])]; ok {
			sb.WriteRune(en)
		} else {
			sb.WriteRune(s[i])
		}
	}
	return sb.String()
}
