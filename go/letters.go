package arabicmatch

import (
	"strings"
	"unicode"
)

const (
	arabicDigits  = "٠١٢٣٤٥٦٧٨٩"
	persianDigits = "۰۱۲۳۴۵۶۷۸۹"
)

// كلمات مشهورة تبدأ بـ "ال" وهي جزء من الكلمة (مكتوبة بدون همزة)
var keepAl = wordSet("المانيا البانيا الف الفين الاف الم الام البوم الماس الاسكا الو " +
	"الان الكتروني الكترونيه الكترونيات الغاء الزامي الزاميه الله")

// لوحة المفاتيح العربية القياسية (Arabic 101): الحرف الإنجليزي ثم الحرف العربي في نفس المكان.
// الترتيب مهم: أول حرف إنجليزي يفوز لما نرجع من العربي.
var keyboard = [...]struct {
	en rune
	ar string
}{
	{'q', "ض"}, {'w', "ص"}, {'e', "ث"}, {'r', "ق"}, {'t', "ف"}, {'y', "غ"}, {'u', "ع"}, {'i', "ه"}, {'o', "خ"}, {'p', "ح"}, {'[', "ج"}, {']', "د"},
	{'a', "ش"}, {'s', "س"}, {'d', "ي"}, {'f', "ب"}, {'g', "ل"}, {'h', "ا"}, {'j', "ت"}, {'k', "ن"}, {'l', "م"}, {';', "ك"}, {'\'', "ط"},
	{'z', "ئ"}, {'x', "ء"}, {'c', "ؤ"}, {'v', "ر"}, {'b', "لا"}, {'n', "ى"}, {'m', "ة"}, {',', "و"}, {'.', "ز"}, {'/', "ظ"}, {'`', "ذ"},
	{'H', "أ"}, {'Y', "إ"}, {'N', "آ"}, {'G', "لأ"}, {'T', "لإ"}, {'B', "لآ"}, {'?', "؟"}, {'K', "،"}, {'P', "؛"}, {'J', "ـ"},
}

var (
	enToAr = map[rune]string{}
	arToEn = map[string]rune{}
)

func init() {
	for _, k := range keyboard {
		enToAr[k.en] = k.ar
		if _, ok := arToEn[k.ar]; !ok {
			arToEn[k.ar] = unicode.ToLower(k.en)
		}
	}
}

// حروف تتلخبط في الكتابة واللهجة
var confusable = func() map[[2]rune]bool {
	set := map[[2]rune]bool{}
	for _, p := range []string{"ضظ", "ذز", "ذد", "ثس", "ثت", "صس", "طت", "قغ", "حه"} {
		r := []rune(p)
		set[[2]rune{r[0], r[1]}] = true
		set[[2]rune{r[1], r[0]}] = true
	}
	return set
}()

func wordSet(words string) map[string]bool {
	set := map[string]bool{}
	for _, w := range strings.Fields(words) {
		set[w] = true
	}
	return set
}

// التشكيل والعلامات القرآنية والألف الخنجرية
func isDiacritic(c rune) bool {
	switch {
	case c >= 0x0610 && c <= 0x061A, c >= 0x064B && c <= 0x065F, c == 0x0670,
		c >= 0x06D6 && c <= 0x06DC, c >= 0x06DF && c <= 0x06E8, c >= 0x06EA && c <= 0x06ED:
		return true
	}
	return false
}

func isAlef(c rune) bool { return c == 0x0623 || c == 0x0625 || c == 0x0622 || c == 0x0671 }

func isSpace(c rune) bool { return c == 0xFEFF || (c != 0x85 && unicode.IsSpace(c)) }

func isWord(c rune) bool { return unicode.IsLetter(c) || unicode.IsMark(c) || unicode.IsNumber(c) }

func hasArabic(s string) bool {
	return strings.ContainsFunc(s, func(c rune) bool { return c >= 0x0600 && c <= 0x06FF })
}

func hasLatin(s string) bool {
	return strings.ContainsFunc(s, func(c rune) bool { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') })
}

func westernDigit(c rune) rune {
	switch {
	case c >= '٠' && c <= '٩':
		return c - '٠' + '0'
	case c >= '۰' && c <= '۹':
		return c - '۰' + '0'
	}
	return c
}

// توحيد خفيف لمقارنة الكلمات بقائمة keepAl
func light(c rune) rune {
	switch {
	case isAlef(c):
		return 'ا'
	case c == 'ة':
		return 'ه'
	case c == 'ى':
		return 'ي'
	}
	return c
}
