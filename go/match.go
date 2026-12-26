// Package arabicmatch normalizes Arabic text and matches it with tolerance for
// spelling variants, typos, the wrong keyboard layout, and names written in
// Arabic or Latin letters.
//
// It gives the same results as the JavaScript library arabic-match:
// https://github.com/adawat-ar/arabic-match
package arabicmatch

import (
	"math"
	"sort"
	"strings"
)

// MatchOptions controls matching. The zero value is the recommended default.
type MatchOptions struct {
	// Names is a strict mode for people's names. It accepts spelling variants
	// and Latin spellings, but rejects similar names such as محمد and محمود.
	Names bool
	// Tolerance returns the number of mistakes allowed for a word of the given
	// length. nil means DefaultTolerance.
	Tolerance func(length int) float64
	// IgnoreAlone lists generic words, such as مدينة, that FindBest does not
	// accept on their own unless they are the whole name.
	IgnoreAlone []string
	// AllowTies lets FindBest return a result when two items match equally well.
	AllowTies bool
	// NoKeyboard stops trying the query as if typed with the wrong layout.
	NoKeyboard bool
	// Prefixes also tries the query without letters before "ال": بالرياض.
	// Auto means on, except with Names.
	Prefixes Toggle
	// Conjunctions also tries the query without a leading و ب ل ف: وجدة.
	Conjunctions bool
	// Normalize controls the normalization applied before comparing.
	Normalize NormalizeOptions
}

// Via says how a match was found.
type Via string

const (
	ViaText            Via = ""                // the text itself
	ViaPrefix          Via = "prefix"          // after removing letters before the word
	ViaKeyboard        Via = "keyboard"        // after fixing the keyboard layout
	ViaTransliteration Via = "transliteration" // an Arabic name against a Latin one
)

// Match is one result.
type Match struct {
	Value string
	Index int     // position in the list that was passed in
	Score float64 // 0 is an exact match, and lower is better
	Via   Via
}

// Exact reports whether the texts are equal after normalization.
func (m Match) Exact() bool { return m.Score == 0 }

// Candidate is an item with alternative names.
type Candidate struct {
	Value   string
	Aliases []string
}

func (c *Candidate) names() []string {
	var names []string
	for _, s := range append([]string{c.Value}, c.Aliases...) {
		if s != "" {
			names = append(names, s)
		}
	}
	return names
}

func candidates(values []string) []Candidate {
	out := make([]Candidate, len(values))
	for i, v := range values {
		out[i].Value = v
	}
	return out
}

// DefaultTolerance is the number of spelling mistakes allowed for a word length.
func DefaultTolerance(length int) float64 {
	switch {
	case length <= 3:
		return 0
	case length <= 6:
		return 1
	}
	return 2
}

// IsMatch reports whether two texts are the same, allowing for spelling mistakes.
func IsMatch(a, b string, options ...MatchOptions) bool {
	_, ok := FindBest(a, []string{b}, options...)
	return ok
}

// FindBest returns the closest item in a list. ok is false when nothing is
// close enough, or when two items match equally well.
func FindBest(query string, values []string, options ...MatchOptions) (match Match, ok bool) {
	return FindBestCandidate(query, candidates(values), options...)
}

// FindBestCandidate is FindBest for items with alternative names.
func FindBestCandidate(query string, items []Candidate, options ...MatchOptions) (match Match, ok bool) {
	o := first(options)
	m := newMatcher(query, &o)
	if len(m.variants[0].runes) < 2 {
		return Match{}, false
	}
	hits := m.hits(items, false)
	if len(hits) == 0 {
		return Match{}, false
	}
	best := hits[0]
	for _, h := range hits {
		if h.rank < best.rank {
			best = h
		}
	}
	if best.match.Score > 0 {
		for _, w := range o.IgnoreAlone {
			if m.norm(w, true) == m.variants[0].text {
				return Match{}, false
			}
		}
		for _, h := range hits {
			if !o.AllowTies && h.match.Index != best.match.Index && h.match.Score == best.match.Score {
				return Match{}, false
			}
		}
	}
	return best.match, true
}

// Search filters a list by a query and sorts it from the closest to the furthest.
func Search(query string, values []string, options ...MatchOptions) []Match {
	return SearchCandidates(query, candidates(values), options...)
}

// SearchCandidates is Search for items with alternative names.
func SearchCandidates(query string, items []Candidate, options ...MatchOptions) []Match {
	o := first(options)
	m := newMatcher(query, &o)
	if m.variants[0].text == "" {
		return nil
	}
	hits := m.hits(items, true)
	sort.SliceStable(hits, func(i, j int) bool {
		if hits[i].rank != hits[j].rank {
			return hits[i].rank < hits[j].rank
		}
		return hits[i].gap < hits[j].gap // عند التساوي: الأقرب في الطول
	})
	out := make([]Match, len(hits))
	for i, h := range hits {
		out[i] = h.match
	}
	return out
}

// كلمة أو جملة بعد التطبيع، مع اللي نحتاجه في المقارنة
type phrase struct {
	text  string
	runes []rune
	core  int // الطول بدون "ال" عشان "الليل" و"الخيل" ما يتطابقون بسببها
}

func newPhrase(s string) phrase {
	p := phrase{text: s, runes: []rune(s)}
	r := p.runes
	p.core = len(r)
	for i := 0; i+3 < len(r); i++ {
		if r[i] == 'ا' && r[i+1] == 'ل' && (i == 0 || r[i-1] == ' ') && !isSpace(r[i+2]) && !isSpace(r[i+3]) {
			p.core -= 2
		}
	}
	return p
}

// الأسماء المركّبة: عبدالرحمن = عبد الرحمن ، ابومحمد = أبو محمد
func compact(s string) phrase {
	s = strings.ReplaceAll(s, " ", "")
	return newPhrase(compounds.Replace(s))
}

var compounds = strings.NewReplacer("عبدال", "عبد", "ابوال", "ابو", "ابيال", "ابي", "امال", "ام")

type variant struct {
	phrase
	compact phrase
	tokens  []phrase
	penalty float64
	via     Via
}

type matcher struct {
	query         string
	o             *MatchOptions
	tolerance     func(int) float64
	variants      []variant
	length        int
	latin, arabic bool
}

func newMatcher(query string, o *MatchOptions) *matcher {
	m := &matcher{query: query, o: o, tolerance: o.Tolerance}
	if m.tolerance == nil {
		m.tolerance = DefaultTolerance
	}
	base := m.norm(query, true)
	m.add(base, 0, ViaText, true)
	m.add(m.norm(query, false), 0, ViaText, false) // نقارن كمان مع "ال" (المانيا = ألمانيا)
	m.length = len(m.variants[len(m.variants)-1].runes)
	if o.Prefixes.or(!o.Names) {
		m.add(stripPrefix(base, articlePrefix), 1, ViaPrefix, false)
		// و ب ل ف بدون "ال": مطفية افتراضياً لأنها غالباً من أصل الكلمة (وردة، وزير، بحر)
		if o.Conjunctions {
			m.add(stripPrefix(base, conjunction), 1, ViaPrefix, false)
		}
	}
	m.latin = hasLatin(query) && !hasArabic(query)
	m.arabic = hasArabic(query) && !hasLatin(query)
	if !o.NoKeyboard && (m.latin || m.arabic) {
		m.add(m.norm(FixKeyboard(query), true), 1, ViaKeyboard, false)
	}
	return m
}

func (m *matcher) norm(s string, article bool) string {
	return normalize(s, &m.o.Normalize, article && m.o.Normalize.Article.or(true))
}

func (m *matcher) add(text string, penalty float64, via Via, always bool) {
	v := variant{phrase: newPhrase(text), compact: compact(text), penalty: penalty, via: via}
	if !always {
		if len(v.runes) < 2 {
			return
		}
		for i := range m.variants {
			if m.variants[i].text == text {
				return
			}
		}
	}
	for _, t := range strings.Split(text, " ") {
		if p := newPhrase(t); len(p.runes) >= 3 {
			v.tokens = append(v.tokens, p)
		}
	}
	m.variants = append(m.variants, v)
}

// حروف قبل "ال": بالرياض، والرياض، للمدرسة
func articlePrefix(s []rune) int {
	if len(s) >= 3 && strings.ContainsRune("وفبك", s[0]) && s[1] == 'ا' && s[2] == 'ل' {
		return 3
	}
	if len(s) >= 2 && s[0] == 'ل' && s[1] == 'ل' {
		return 2
	}
	return 0
}

func conjunction(s []rune) int {
	if len(s) > 0 && strings.ContainsRune("وبلف", s[0]) {
		return 1
	}
	return 0
}

// يحذف البادئة من أول كل كلمة إذا باقي بعدها 3 حروف على الأقل
func stripPrefix(text string, prefix func([]rune) int) string {
	s := []rune(text)
	out := make([]rune, 0, len(s))
	for i := 0; i < len(s); i++ {
		if i == 0 || isSpace(s[i-1]) {
			if n := prefix(s[i:]); n > 0 && i+n+2 < len(s) && !isSpace(s[i+n]) && !isSpace(s[i+n+1]) && !isSpace(s[i+n+2]) {
				i += n
			}
		}
		out = append(out, s[i])
	}
	return string(out)
}

type hit struct {
	match Match
	rank  float64 // نرتّب عليه
	gap   int
}

func (m *matcher) hits(items []Candidate, searching bool) []hit {
	var hits []hit
	for i := range items {
		h := m.score(items[i].names(), searching)
		if !math.IsInf(h.match.Score, 1) {
			h.match.Value, h.match.Index = items[i].Value, i
			hits = append(hits, h)
		}
	}
	return hits
}

// اللي يغطي جزء صغير من الإجابة ينزل تحت اللي يطابقها كاملة مع خطأ إملائي
const partPenalty = 4.5

func (m *matcher) score(names []string, searching bool) hit {
	best := hit{match: Match{Score: math.Inf(1)}, rank: math.Inf(1), gap: math.MaxInt}
	var keys []string
	for _, article := range [...]bool{true, false} {
	next:
		for _, name := range names {
			key := m.norm(name, article)
			for _, k := range keys {
				if k == key {
					continue next
				}
			}
			keys = append(keys, key)
			p, c := newPhrase(key), compact(key)
			best.gap = min(best.gap, abs(len(p.runes)-m.length))
			for i := range m.variants {
				v := &m.variants[i]
				d, part := m.pair(v, &p, &c, searching)
				if searching && math.IsInf(d, 1) && v.text != "" && strings.HasPrefix(key, v.text) {
					d = 2 // بداية الكلمة تكفي في البحث
				}
				d += v.penalty
				rank := d
				if part {
					rank += partPenalty
				}
				if rank < best.rank {
					best.match.Score, best.rank, best.match.Via = d, rank, v.via
				}
			}
		}
	}
	if m.o.Names {
		if d := m.transliterated(names); d < best.rank {
			best.match.Score, best.rank, best.match.Via = d, d, ViaTransliteration
		}
	}
	return best
}

// درجة المطابقة (الأقل أفضل)، وهل العنصر يغطي جزء صغير من الإجابة:
// 0 تطابق كامل، 1 الاسم موجود داخل الإجابة، 2 الإجابة جزء من الاسم،
// 3+ تطابق مع أخطاء إملائية (الحرف الشبيه = نص خطأ)، +Inf ما فيه تطابق
func (m *matcher) pair(v *variant, key, keyCompact *phrase, searching bool) (score float64, part bool) {
	if v.text == key.text || v.compact.text == keyCompact.text {
		return 0, false
	}
	n := len(key.runes)
	// "الأمير سلطان" من "مطار الأمير سلطان بن عبدالعزيز"
	part = float64(len(keyCompact.runes)) < float64(len(v.compact.runes))*0.6
	// وضع الأسماء: الاسم لازم يكون كلمة كاملة، مو جزء من كلمة
	if m.o.Names {
		if n >= 3 && containsWord(v.text, key.text) {
			return 1, part
		}
	} else if n >= 4 && strings.Contains(v.text, key.text) {
		return 1, part
	}
	if n >= 3 {
		for i := range v.tokens {
			if v.tokens[i].text == key.text {
				return 1, part
			}
		}
	}
	if len(v.runes) >= 4 && containsWord(key.text, v.text) {
		return 2, false
	}
	best, bestPart := math.Inf(1), false
	if len(v.compact.runes) >= 3 && len(keyCompact.runes) >= 3 {
		best = m.near(&v.compact, keyCompact, searching)
	}
	if n >= 3 {
		for i := range v.tokens {
			if v.tokens[i].text == v.text {
				continue
			}
			if d := m.near(&v.tokens[i], key, false); d < best {
				best, bestPart = d, part
			}
		}
	}
	return best, bestPart
}

func containsWord(text, word string) bool {
	return strings.Contains(" "+text+" ", " "+word+" ")
}

// loose: في البحث نمشي على الكلمة الأطول، عشان "قال" تلقى "قيال"
func (m *matcher) near(a, b *phrase, loose bool) float64 {
	shortest := min(a.core, b.core)
	var limit float64
	if m.o.Names { // حرف شبيه واحد أو همزة للأسماء القصيرة، واثنين للطويلة، وما فيه غيرها
		limit = 1
		if shortest <= 6 {
			limit = 0.5
		}
	} else {
		ta, tb := m.tolerance(a.core), m.tolerance(b.core)
		if limit = math.Min(ta, tb); loose {
			limit = math.Max(ta, tb)
		}
		if limit == 0 && shortest >= 3 {
			limit = 0.5 // الكلمات القصيرة تقبل حرف شبيه واحد بس
		}
	}
	if float64(abs(len(a.runes)-len(b.runes)))*0.5 > limit { // فرق الطول لحاله يتعدّى المسموح
		return math.Inf(1)
	}
	if d := editDistance(a.runes, b.runes, m.o.Names, true, limit); d <= limit {
		return 3 + d
	}
	return math.Inf(1)
}

// اسم لاتيني مقابل اسم عربي (أو العكس): Mohammed = محمد
func (m *matcher) transliterated(names []string) float64 {
	best := math.Inf(1)
	for _, name := range names {
		ar, la := hasArabic(name), hasLatin(name)
		d := best
		switch {
		case m.latin && ar && !la:
			d = TranslitDistance(m.query, name)
		case m.arabic && la && !ar:
			d = TranslitDistance(name, m.query)
		}
		if d <= sameName {
			best = math.Min(best, 3+d)
		}
	}
	return best
}

func abs(x int) int {
	if x < 0 {
		return -x
	}
	return x
}

// AreConfusable reports whether two letters are often mixed up, such as ض and ظ.
func AreConfusable(a, b rune) bool { return confusable[[2]rune{a, b}] }

// DistanceMode selects how Distance counts mistakes.
type DistanceMode int

const (
	// Plain is the ordinary Levenshtein distance.
	Plain DistanceMode = iota
	// Confusable counts a similar letter, a missing "ء" or a doubled letter
	// (جددة) as half a mistake, and swapping two neighbors (الرايض) as one.
	Confusable
	// NamesOnly counts any change other than a similar letter or "ء" as 10,
	// which means a different name.
	NamesOnly
)

// Distance counts the edits between two texts.
func Distance(a, b string, mode ...DistanceMode) float64 {
	m := first(mode)
	return editDistance([]rune(a), []rune(b), m == NamesOnly, m != Plain, math.Inf(1))
}

// limit: إذا المسافة أكيد بتتعدّاه نوقف بدري ونرجّع +Inf
func editDistance(a, b []rune, names, weighted bool, limit float64) float64 {
	hard := 1.0
	if names {
		hard = 10
	}
	typing := weighted && !names // أخطاء الكتابة السريعة: حرف مكرر، أو حرفين متبادلين. الأسماء ما نتساهل فيها
	// تكلفة زيادة أو نقص الحرف: الهمزة ناس كثير ما يكتبونها (سما = سماء)
	cost := func(s []rune, i int) float64 {
		if (weighted && s[i] == 'ء') || (typing && i > 0 && s[i] == s[i-1]) {
			return 0.5
		}
		return hard
	}
	n := len(b) + 1
	buf := make([]float64, 3*n)
	before, prev, cur := buf[:n], buf[n:2*n], buf[2*n:]
	for j := range b {
		prev[j+1] = prev[j] + cost(b, j)
	}
	low := 0.0
	for i, x := range a {
		w := cost(a, i)
		cur[0] = prev[0] + w
		rowMin := cur[0]
		for j, y := range b {
			d := prev[j]
			if x != y {
				if weighted && AreConfusable(x, y) {
					d += 0.5
				} else {
					d += hard
				}
				if typing && i > 0 && j > 0 && x == b[j-1] && y == a[i-1] {
					d = min(d, before[j-1]+1)
				}
			}
			d = min(d, prev[j+1]+w, cur[j]+cost(b, j))
			cur[j+1] = d
			rowMin = min(rowMin, d)
		}
		if rowMin > limit && low > limit {
			return math.Inf(1)
		}
		low = rowMin
		before, prev, cur = prev, cur, before
	}
	return prev[len(b)]
}

// Similarity returns how alike two texts are after normalization, from 0 to 1.
func Similarity(a, b string, options ...NormalizeOptions) float64 {
	o := first(options)
	form := func(s string) []rune {
		return []rune(strings.ReplaceAll(normalize(s, &o, o.Article.or(true)), " ", ""))
	}
	x, y := form(a), form(b)
	length := max(len(x), len(y))
	if length == 0 {
		return 1
	}
	return 1 - editDistance(x, y, false, true, math.Inf(1))/float64(length)
}
