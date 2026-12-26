package arabicmatch

import (
	"math"
	"strings"
)

// مطابقة الأسماء بين الكتابة العربية واللاتينية: محمد = Mohammed = Muhammad = Mo7amed
//
// نحوّل الاسمين لوحدات صوتية، ونحسب أقل تكلفة لمطابقتها حرف بحرف.
// الحركات القصيرة ما تنكتب بالعربي، فحرف علة قصير في الاسم اللاتيني ما يُحسب خطأ.
// أما الحرف الطويل (ا و ي) والتاء المربوطة فلازم يقابلها حرف علة مناسب، عشان حسن ≠ حسين ومنير ≠ منيرة.

// الحرف اللاتيني (أو الرقم في العربيزي) ← الحروف العربية اللي ممكن يمثّلها
var consonants = map[string]string{
	"b": "ب", "p": "ب", "t": "تطة", "th": "ثذظت", "j": "ج", "dj": "ج", "g": "جقغك", "h": "حهة", "kh": "خ",
	"d": "دض", "dh": "ذضظ", "r": "ر", "z": "زذظ", "s": "سصث", "sh": "ش", "ch": "ش", "gh": "غ", "f": "ف",
	"v": "ف", "ph": "ف", "q": "قك", "k": "كق", "c": "كقس", "l": "ل", "m": "م", "n": "ن", "w": "و", "y": "ي",
	"2": "ء", "3": "ع", "5": "خ", "6": "ط", "7": "ح", "8": "ق", "9": "ص",
}

var vowels = map[string]rune{
	"a": 'a', "e": 'i', "i": 'i', "o": 'u', "u": 'u',
	"aa": 'a', "ee": 'i', "ii": 'i', "ei": 'i', "ai": 'i', "ay": 'i', "ie": 'i', "ey": 'i',
	"oo": 'u', "ou": 'u', "uu": 'u', "oe": 'u',
}

var (
	diphthongs = wordSet("ai ei ay ey ie oe")
	digraphs   = wordSet("kh gh sh th dh")
	// الأطول أول: "أبو" قبل "أ"
	compoundHeads = [...]string{"عبد", "ابو", "أبو", "ابي", "أبي", "ام", "أم", ""}
)

const sunLetters = "تثدذرزسشصضطظلن"

type kind int

const (
	consonant kind = iota
	vowel
	glottal
	other
	long
	taMarbuta
	articleAlef
	articleLam
)

type unit struct {
	text    string
	kind    kind
	drop    float64 // تكلفة حذفه إذا ما يقابله شي في الاسم الثاني
	strongU bool    // "ou" في آخر الكلمة ما تقابل "ع": Masoud ≠ مسعد
	weakE   bool    // "e" بعد "a" كسرة مو ياء: Salem ≠ سليم. إلا إذا لصقت فيها: Ismael = إسماعيل
	servant bool    // أسماء "عبد": Abdou Khalik = عبد الخالق ، وما فيها لبس بين Hakem وحكيم
}

// TranslitDistance measures how far a name in Latin letters is from a name in
// Arabic letters. 0 means the same name.
func TranslitDistance(latin, arabic string) float64 {
	units := arabicUnits(arabic)
	best := math.Inf(1)
	for reading := 0; reading < 4; reading++ {
		best = math.Min(best, align(latinUnits(latin, reading&1 != 0, reading&2 != 0), units))
	}
	return best
}

// IsSameName reports whether a Latin spelling and an Arabic name are the same:
// Mohammed and محمد.
func IsSameName(latin, arabic string) bool { return TranslitDistance(latin, arabic) <= sameName }

const sameName = 0.6

// split: نقرأ "ai" حرفين (Ismail) ، apart: نقرأ "sh" حرفين (Ishaq = إسحاق)
func latinUnits(text string, split, apart bool) []unit {
	var units []unit
	var word []byte
	flush := func() {
		for _, u := range latinWord(string(word), split, apart) {
			// Abdur Rahman ← Abdurahman
			if n := len(units); n == 0 || units[n-1].text != u.text || consonants[u.text] == "" {
				units = append(units, u)
			}
		}
		word = word[:0]
	}
	for _, c := range text {
		dotted := c == 'İ' // حرفين (i ونقطة)، والنقطة تفصل مثل باقي النسخ
		switch {
		case dotted:
			c = 'i'
		case c == 0x212A:
			c = 'k'
		case c >= 'A' && c <= 'Z':
			c += 'a' - 'A'
		case c == '’':
			c = '\''
		}
		if (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '\'' {
			if c != 'y' || len(word) == 0 || word[len(word)-1] != 'y' { // Sayyid ← Sayid
				word = append(word, byte(c))
			}
			if !dotted {
				continue
			}
		}
		flush()
	}
	flush()
	return units
}

func latinWord(s string, split, apart bool) []unit {
	var units []unit
	for i := 0; i < len(s); {
		u := s[i:min(i+2, len(s))]
		if (consonants[u] == "" && vowels[u] == 0) || (apart && digraphs[u]) {
			u = s[i : i+1]
		}
		i += len(u)
		if split && diphthongs[u] { // Ismail: "ai" ممكن تكون حرفين (ا ، ي)
			second := u[1:]
			if second == "y" {
				second = "i"
			}
			// حرف من "ai" ما يقابله شي: Hussein ≠ حسن
			units = append(units, unit{text: u[:1], kind: vowel, drop: 0.5}, unit{text: second, kind: vowel, drop: 0.5})
			continue
		}
		switch {
		case consonants[u] != "":
			if n := len(units); n > 0 && units[n-1].text == u {
				continue // mm ← m
			}
			units = append(units, unit{text: u, kind: consonant, drop: 1})
		case vowels[u] != 0:
			units = append(units, unit{text: u, kind: vowel, drop: float64(len(u) - 1)})
		case u == "'":
			units = append(units, unit{text: u, kind: glottal})
		default:
			units = append(units, unit{text: u, kind: other, drop: 1})
		}
	}
	return markWritten(units)
}

// حرف العلة القصير عادةً ما ينكتب بالعربي، فإذا ما لقى مقابل ما نحسبه خطأ. نستثني الأماكن اللي لازم ينكتب فيها:
//   - أول الكلمة: Ahmed ≠ الحميد ، وآخرها: Maliki ≠ الملك
//   - "u" في آخر مقطع: Mahmud ≠ محمد. إلا إذا قبلها "u": Yusuf = يوسف
//   - "a" بعد "iy" أو "i" في أول الكلمة: Ziyad ≠ زيد
//   - "i" قبل "a" في آخرها: Nadia ≠ ندى
func markWritten(units []unit) []unit {
	end := len(units) - 1
	firstV, lastV, earlier := -1, -1, ""
	for i, u := range units {
		if u.kind != vowel {
			continue
		}
		if firstV < 0 {
			firstV = i
		}
		if lastV >= 0 {
			earlier = units[lastV].text
		}
		lastV = i
	}
	isU := func(u string) bool { return vowels[u] == 'u' }
	out := make([]unit, len(units))
	for i, x := range units {
		u, before := x.text, ""
		if i > 0 {
			before = units[i-1].text
		}
		closing := i == lastV && i == end-1 // حرف العلة الأخير في الكلمة وبعده حرف واحد
		if x.kind == vowel && x.drop == 0 {
			inside := u == "a" && i > 1 && i < end
			if i == 0 ||
				(i == end && u != "e" && !(before == "h" && u == "a")) || // Taha = طه
				(isU(u) && closing && earlier != "" && !isU(earlier)) ||
				(inside && before == "y" && (firstV == i || firstV == i-2)) || // Zyad ، Ziyad
				(inside && before == "i" && firstV == i-1) || // Ziad
				(u == "i" && i == end-1 && units[end].text == "a") {
				x.drop = 0.7
			}
		}
		if u == "h" && i == end {
			x.drop = 0.5 // Fatimah
		}
		if u == "w" && i < end && isU(units[i+1].text) {
			x.drop = 0.3 // Dawood = داود
		}
		x.strongU = isU(u) && closing && i > 1
		x.weakE = u == "e" && closing && earlier == "a" && before != "a"
		out[i] = x
	}
	return out
}

func arabicUnits(text string) []unit {
	text = strings.Map(func(c rune) rune {
		switch {
		case isDiacritic(c), c == 'ـ', c == 0x06DD, c == 0x06DE, c == 0x06E9:
			return -1
		case c >= 0x0621 && c <= 0x064A:
			return c
		}
		return ' '
	}, text)
	var all []unit
	previous := ""
	for _, w := range strings.Fields(text) {
		word := []rune(w)
		start, servant := 0, false
		// "ال" التعريف، حتى داخل الأسماء المركّبة: عبدالرحمن ، أبوبكر
		for _, head := range compoundHeads {
			h := []rune(head)
			if len(word) < len(h)+4 || !strings.HasPrefix(w, head+"ال") {
				continue
			}
			servant = head == "عبد" || (head == "" && previous == "عبد")
			for _, c := range h {
				all = append(all, arabicUnit(c, len(all) == 0, false, false))
			}
			all = append(all, unit{text: "ا", kind: articleAlef}, unit{text: "ل", kind: articleLam, servant: servant})
			start = len(h) + 2
			break
		}
		stem := word[start:]
		for i, c := range stem {
			u := arabicUnit(c, i == 0, i == len(stem)-1, start > 0)
			u.servant = servant
			// حرف علة لاتيني واحد يغطي الحرفين: Adel = عادل ، Isa = عيسى. بس Ali ≠ عالي
			if i == 0 && len(stem) > 1 && strings.ContainsRune("عءأإآ", c) && strings.ContainsRune("اوي", stem[1]) &&
				!(stem[1] == 'ا' && stem[len(stem)-1] == 'ي') {
				u.drop = 0.3
			}
			all = append(all, u)
		}
		previous = w
	}
	// الحرف المكرر يصير واحد (الله ، محمّد بعد حذف الشدة)
	units := make([]unit, 0, len(all))
	for i, u := range all {
		if i > 0 && all[i-1].text == u.text && all[i-1].kind != articleLam && u.kind != long && u.kind != articleLam {
			continue
		}
		units = append(units, u)
	}
	// لام "ال" تختفي قبل الحروف الشمسية بس: Abdurrahman ، Ash-Shehri. أما Ahmed ≠ الحميد
	for i := range units {
		if units[i].kind == articleLam && !units[i].servant && !(i+1 < len(units) && strings.Contains(sunLetters, units[i+1].text)) {
			units[i].drop = 1
		}
	}
	return units
}

func arabicUnit(c rune, isFirst, isLast, afterAl bool) unit {
	u := unit{text: string(c), kind: consonant, drop: 1}
	switch {
	case strings.ContainsRune("عءأإآئؤ", c) || (c == 'ا' && isFirst && !afterAl):
		u.kind, u.drop = glottal, 0.3
		if isFirst {
			u.drop = 0.7 // علي ≠ عالي ، بس Ismail = إسماعيل
		}
	case strings.ContainsRune("اىوي", c):
		u.kind = long
	case c == 'ة':
		u.kind = taMarbuta
	case c == 'ه' && isLast:
		u.drop = 0.5
	}
	return u
}

func substitute(l, a *unit) float64 {
	same := false
	switch l.kind {
	case consonant:
		same = strings.Contains(consonants[l.text], a.text)
	case glottal:
		same = a.kind == glottal
	case vowel:
		v := vowels[l.text]
		switch a.kind {
		case glottal:
			if l.strongU && a.text != "ؤ" {
				return 0.7
			}
			same = true
		case articleAlef:
			same = true
		case long:
			switch a.text {
			case "ي":
				if l.weakE && !a.servant {
					return 0.7
				}
				same = v == 'i'
			case "و":
				same = v == 'u'
			default:
				same = v == 'a'
			}
		default:
			// الهاء في آخر الكلمة: Fatima = فاطمه ، Abdulla = عبدالله
			same = (a.kind == taMarbuta || (a.text == "ه" && a.drop == 0.5)) && (v == 'a' || l.text == "e")
		}
	}
	if same {
		return 0
	}
	return 1
}

func align(latin, arabic []unit) float64 {
	if len(latin) == 0 || len(arabic) == 0 {
		return math.Inf(1)
	}
	prev := make([]float64, len(arabic)+1)
	cur := make([]float64, len(arabic)+1)
	for j := range arabic {
		prev[j+1] = prev[j] + arabic[j].drop
		// "ال" كلها ممكن ما تنكتب باللاتيني: Qahtani = القحطاني
		if arabic[j].kind == articleLam {
			prev[j+1] = math.Min(prev[j+1], prev[j-1])
		}
	}
	for i := range latin {
		l := &latin[i]
		cur[0] = prev[0] + l.drop
		for j := range arabic {
			d := math.Min(prev[j+1]+l.drop, cur[j]+arabic[j].drop)
			d = math.Min(d, prev[j]+substitute(l, &arabic[j]))
			if arabic[j].kind == articleLam {
				d = math.Min(d, cur[j-1])
			}
			cur[j+1] = d
		}
		prev, cur = cur, prev
	}
	return math.Floor(prev[len(arabic)]*10+0.5) / 10
}
