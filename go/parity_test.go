package arabicmatch

import (
	"encoding/json"
	"fmt"
	"math"
	"os"
	"reflect"
	"testing"
)

// كل استدعاء في اختبارات جافاسكربت انسجل مع نتيجته في dart/test/vectors.json،
// وهنا نتأكد إن نسخة Go تطلع نفس النتيجة بالضبط.

type object = map[string]any

func flag(o object, key string, def bool) bool {
	if v, ok := o[key].(bool); ok {
		return v
	}
	return def
}

func toggle(o object, key string) Toggle {
	if v, ok := o[key].(bool); ok {
		if v {
			return On
		}
		return Off
	}
	return Auto
}

func list(v any) []string {
	var out []string
	if l, ok := v.([]any); ok {
		for _, x := range l {
			out = append(out, x.(string))
		}
	}
	return out
}

func normOptions(o object) NormalizeOptions {
	keep := func(k string) bool { return !flag(o, k, true) }
	return NormalizeOptions{
		KeepDiacritics: keep("diacritics"), KeepTatweel: keep("tatweel"), KeepAlef: keep("alef"), KeepTaMarbuta: keep("taMarbuta"),
		KeepAlefMaqsura: keep("alefMaqsura"), KeepHamza: keep("hamza"), KeepPersian: keep("persian"), KeepDigits: keep("digits"),
		KeepPunctuation: keep("punctuation"), KeepCase: keep("lowercase"), KeepSpaces: keep("spaces"),
		Article: toggle(o, "article"), KeepAl: list(o["keepAl"]),
	}
}

func matchOptions(o object) MatchOptions {
	n, _ := o["normalizeOptions"].(object)
	m := MatchOptions{
		Names: flag(o, "names", false), NoKeyboard: !flag(o, "keyboard", true), Prefixes: toggle(o, "prefixes"),
		Conjunctions: flag(o, "conjunctions", false), AllowTies: flag(o, "allowTies", false),
		IgnoreAlone: list(o["ignoreAlone"]), Normalize: normOptions(n),
	}
	if t, ok := o["tolerance"].(float64); ok {
		m.Tolerance = func(int) float64 { return t }
	}
	return m
}

func items(v any) []Candidate {
	var out []Candidate
	for _, x := range v.([]any) {
		if s, ok := x.(string); ok {
			out = append(out, Candidate{Value: s})
		} else {
			o := x.(object)
			out = append(out, Candidate{Value: o["value"].(string), Aliases: list(o["aliases"])})
		}
	}
	return out
}

func result(m Match) object {
	var via any
	if m.Via != ViaText {
		via = string(m.Via)
	}
	return object{"value": m.Value, "index": float64(m.Index), "score": m.Score, "via": via}
}

func number(f float64) any {
	if math.IsInf(f, 1) {
		return "Infinity"
	}
	return f
}

func call(fn string, args []any) any {
	str := func(i int) string {
		if i >= len(args) || args[i] == nil {
			return ""
		}
		return fmt.Sprint(args[i])
	}
	opts := func(i int) object {
		if i < len(args) {
			o, _ := args[i].(object)
			return o
		}
		return nil
	}
	switch fn {
	case "normalize":
		return Normalize(str(0), normOptions(opts(1)))
	case "removeDiacritics":
		return RemoveDiacritics(str(0))
	case "removeTatweel":
		return RemoveTatweel(str(0))
	case "normalizeDigits":
		return NormalizeDigits(str(0))
	case "toArabicDigits":
		return ToArabicDigits(str(0), DigitOptions{flag(opts(1), "persian", false), flag(opts(1), "separators", false)})
	case "isArabic":
		return IsArabic(str(0))
	case "fixKeyboard":
		return FixKeyboard(str(0), map[any]Language{"ar": Arabic, "en": English}[opts(1)["to"]])
	case "areConfusable":
		return AreConfusable([]rune(str(0))[0], []rune(str(1))[0])
	case "distance":
		mode := Plain
		if flag(opts(2), "names", false) {
			mode = NamesOnly
		} else if flag(opts(2), "confusable", false) {
			mode = Confusable
		}
		return number(Distance(str(0), str(1), mode))
	case "similarity":
		return number(Similarity(str(0), str(1), normOptions(opts(2))))
	case "translitDistance":
		return number(TranslitDistance(str(0), str(1)))
	case "isSameName":
		if t, ok := opts(2)["threshold"].(float64); ok {
			return TranslitDistance(str(0), str(1)) <= t
		}
		return IsSameName(str(0), str(1))
	case "isMatch":
		return IsMatch(str(0), str(1), matchOptions(opts(2)))
	case "findBest":
		if m, ok := FindBestCandidate(str(0), items(args[1]), matchOptions(opts(2))); ok {
			return result(m)
		}
		return nil
	case "search":
		out := []any{}
		for _, m := range SearchCandidates(str(0), items(args[1]), matchOptions(opts(2))) {
			if l, ok := opts(2)["limit"].(float64); ok && len(out) >= int(l) {
				break
			}
			out = append(out, result(m))
		}
		return out
	case "highlight", "highlightHTML":
		tag, _ := opts(2)["tag"].(string)
		h := HighlightOptions{ExactOnly: !flag(opts(2), "fuzzy", true), Tag: tag, Match: matchOptions(opts(2))}
		if fn == "highlightHTML" {
			return HighlightHTML(str(0), str(1), h)
		}
		out := []any{}
		for _, p := range Highlight(str(0), str(1), h) {
			out = append(out, object{"text": p.Text, "match": p.Match})
		}
		return out
	}
	panic(fn)
}

// نقارن الحقول المشتركة بس
func plain(v any) any {
	switch v := v.(type) {
	case []any:
		out := make([]any, len(v))
		for i := range v {
			out[i] = plain(v[i])
		}
		return out
	case object:
		out := object{}
		for _, k := range []string{"value", "index", "score", "via", "text", "match"} {
			if x, ok := v[k]; ok {
				out[k] = plain(x)
			}
		}
		return out
	case float64:
		return math.Round(v*1e12) / 1e12
	}
	return v
}

func TestSameResultsAsJavaScript(t *testing.T) {
	file := os.Getenv("VECTORS")
	if file == "" {
		file = "../dart/test/vectors.json"
	}
	data, err := os.ReadFile(file)
	if os.IsNotExist(err) {
		t.Skip("vectors.json is only in the full repository")
	}
	var vectors [][3]any
	if err := json.Unmarshal(data, &vectors); err != nil {
		t.Fatal(err)
	}
	if len(vectors) < 2000 {
		t.Fatal("too few vectors")
	}
	bad := 0
	for _, v := range vectors {
		got, want := plain(call(v[0].(string), v[1].([]any))), plain(v[2])
		if !reflect.DeepEqual(got, want) {
			if bad++; bad <= 5 {
				t.Errorf("%v%q\n want %q\n  got %q", v[0], v[1], want, got)
			}
		}
	}
	t.Logf("%d cases, %d different", len(vectors), bad)
}
