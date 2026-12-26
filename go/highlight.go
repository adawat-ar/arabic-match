package arabicmatch

import (
	"sort"
	"strings"
)

// Part is a piece of a highlighted text.
type Part struct {
	Text  string // exactly as in the original text
	Match bool
}

// HighlightOptions controls Highlight and HighlightHTML.
type HighlightOptions struct {
	ExactOnly bool   // do not accept spelling mistakes
	Tag       string // the HTML tag for HighlightHTML, "mark" by default
	Match     MatchOptions
}

var charOptions = NormalizeOptions{KeepPunctuation: true, KeepSpaces: true}

type span struct{ start, end int }

// Highlight finds the query inside a text, even with diacritics or spelling
// mistakes, and returns the text in parts. The original text is not changed.
func Highlight(text, query string, options ...HighlightOptions) []Part {
	o := first(options)
	if text == "" {
		return nil
	}
	src := []rune(text)
	// تطبيع كل حرف لحاله (بدون حذف "ال" ولا الرموز) عشان نقدر نرجع لمكانه في النص الأصلي
	charKeys := func(s []rune) []string {
		keys := make([]string, len(s))
		for i, c := range s {
			keys[i] = normalize(string(c), &charOptions, false)
		}
		return keys
	}
	q := clean([]rune(strings.Join(charKeys([]rune(query)), "")), false, true)
	if len(q) == 0 {
		return []Part{{Text: text}}
	}

	// النص بعد التطبيع، ومع كل حرف مكانه في الأصل
	keys := charKeys(src)
	var flat []rune
	var where []int
	for i, k := range keys {
		for _, c := range k {
			flat = append(flat, c)
			where = append(where, i)
		}
	}
	var spans []span
	// 1) تطابق مباشر بعد التطبيع
	for at := 0; at+len(q) <= len(flat); at++ {
		if equal(flat[at:at+len(q)], q) {
			spans = append(spans, span{where[at], where[at+len(q)-1] + 1})
		}
	}
	// 2) تطابق تقريبي كلمة بكلمة (أخطاء إملائية، حروف متشابهة، بالرياض...)
	if !o.ExactOnly {
		exact := spans[:len(spans):len(spans)]
		o.Match.NoKeyboard = true
		words := wordSpans(src)
		count := strings.Count(string(q), " ") + 1
	next:
		for w := 0; w+count <= len(words); w++ {
			s := span{words[w].start, words[w+count-1].end}
			for _, e := range exact {
				if e.start < s.end && e.end > s.start {
					continue next // فيها تطابق مباشر: نكتفي فيه
				}
			}
			if IsMatch(string(src[s.start:s.end]), query, o.Match) {
				spans = append(spans, s)
			}
		}
	}
	if len(spans) == 0 {
		return []Part{{Text: text}}
	}

	// نمدّ نهاية كل جزء عشان تشمل الحركات اللي بعده، وندمج المتداخل
	sort.SliceStable(spans, func(i, j int) bool { return spans[i].start < spans[j].start })
	var merged []span
	for _, s := range spans {
		for s.end < len(src) && keys[s.end] == "" && isWord(src[s.end]) {
			s.end++
		}
		if n := len(merged); n > 0 && s.start <= merged[n-1].end {
			merged[n-1].end = max(merged[n-1].end, s.end)
		} else {
			merged = append(merged, s)
		}
	}
	var parts []Part
	pos := 0
	for _, s := range merged {
		if s.start > pos {
			parts = append(parts, Part{Text: string(src[pos:s.start])})
		}
		parts = append(parts, Part{Text: string(src[s.start:s.end]), Match: true})
		pos = s.end
	}
	if pos < len(src) {
		parts = append(parts, Part{Text: string(src[pos:])})
	}
	return parts
}

var escaper = strings.NewReplacer("&", "&amp;", "<", "&lt;", ">", "&gt;", `"`, "&quot;", "'", "&#39;")

// HighlightHTML returns the text as escaped HTML with the match inside <mark>.
func HighlightHTML(text, query string, options ...HighlightOptions) string {
	tag := first(options).Tag
	if tag == "" {
		tag = "mark"
	}
	var sb strings.Builder
	for _, p := range Highlight(text, query, options...) {
		if p.Match {
			sb.WriteString("<" + tag + ">" + escaper.Replace(p.Text) + "</" + tag + ">")
		} else {
			sb.WriteString(escaper.Replace(p.Text))
		}
	}
	return sb.String()
}

func wordSpans(s []rune) []span {
	var words []span
	for i := 0; i < len(s); {
		j := i
		for j < len(s) && isWord(s[j]) {
			j++
		}
		if j > i {
			words = append(words, span{i, j})
		}
		i = max(j, i+1)
	}
	return words
}

func equal(a, b []rune) bool {
	for i := range a {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}
