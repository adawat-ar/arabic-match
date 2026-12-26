// كل استدعاء في اختبارات جافاسكربت انسجل مع نتيجته في dart/test/vectors.json،
// وهنا نتأكد إن نسخة Rust تطلع نفس النتيجة بالضبط.
use arabic_match::*;
use serde_json::{json, Value};

fn flag(o: &Value, key: &str, default: bool) -> bool {
    o[key].as_bool().unwrap_or(default)
}

fn list(v: &Value) -> Vec<String> {
    v.as_array().map(|l| l.iter().map(text).collect()).unwrap_or_default()
}

fn text(v: &Value) -> String {
    match v {
        Value::Null => String::new(),
        Value::String(s) => s.clone(),
        v => v.to_string(),
    }
}

fn norm(o: &Value) -> NormalizeOptions {
    NormalizeOptions {
        diacritics: flag(o, "diacritics", true),
        tatweel: flag(o, "tatweel", true),
        alef: flag(o, "alef", true),
        ta_marbuta: flag(o, "taMarbuta", true),
        alef_maqsura: flag(o, "alefMaqsura", true),
        hamza: flag(o, "hamza", true),
        persian: flag(o, "persian", true),
        digits: flag(o, "digits", true),
        punctuation: flag(o, "punctuation", true),
        lowercase: flag(o, "lowercase", true),
        spaces: flag(o, "spaces", true),
        article: o["article"].as_bool(),
        keep_al: list(&o["keepAl"]),
    }
}

fn options(o: &Value) -> MatchOptions {
    MatchOptions {
        names: flag(o, "names", false),
        tolerance: match o["tolerance"].as_u64() {
            None => default_tolerance,
            Some(0) => |_| 0.0,
            Some(1) => |_| 1.0,
            Some(2) => |_| 2.0,
            Some(3) => |_| 3.0,
            t => panic!("{t:?}"),
        },
        ignore_alone: list(&o["ignoreAlone"]),
        allow_ties: flag(o, "allowTies", false),
        keyboard: flag(o, "keyboard", true),
        prefixes: o["prefixes"].as_bool(),
        conjunctions: flag(o, "conjunctions", false),
        normalize: norm(&o["normalizeOptions"]),
    }
}

fn items(v: &Value) -> Vec<Candidate> {
    let item = |x: &Value| match x {
        Value::Object(_) => Candidate::new(text(&x["value"]), list(&x["aliases"])),
        x => Candidate::new(text(x), [""; 0]),
    };
    v.as_array().unwrap().iter().map(item).collect()
}

fn result(m: Match) -> Value {
    let via = match m.via {
        Via::Text => None,
        Via::Prefix => Some("prefix"),
        Via::Keyboard => Some("keyboard"),
        Via::Transliteration => Some("transliteration"),
    };
    json!({"value": m.value, "index": m.index, "score": m.score, "via": via})
}

fn number(f: f64) -> Value {
    if f.is_infinite() {
        json!("Infinity")
    } else {
        json!(f)
    }
}

fn call(name: &str, args: &[Value]) -> Value {
    let arg = |i: usize| args.get(i).cloned().unwrap_or_default();
    let (a, b, o1, o2) = (text(&arg(0)), text(&arg(1)), arg(1), arg(2));
    match name {
        "normalize" => json!(normalize_with(&a, &norm(&o1))),
        "removeDiacritics" => json!(remove_diacritics(&a)),
        "removeTatweel" => json!(remove_tatweel(&a)),
        "normalizeDigits" => json!(normalize_digits(&a)),
        "toArabicDigits" => {
            let o = DigitOptions { persian: flag(&o1, "persian", false), separators: flag(&o1, "separators", false) };
            json!(to_arabic_digits_with(&a, o))
        }
        "isArabic" => json!(is_arabic(&a)),
        "fixKeyboard" => json!(match o1["to"].as_str() {
            Some("ar") => fix_keyboard_to(&a, Language::Arabic),
            Some("en") => fix_keyboard_to(&a, Language::English),
            _ => fix_keyboard(&a),
        }),
        "areConfusable" => json!(are_confusable(a.chars().next().unwrap(), b.chars().next().unwrap())),
        "distance" => {
            let mode = if flag(&o2, "names", false) {
                DistanceMode::Names
            } else if flag(&o2, "confusable", false) {
                DistanceMode::Confusable
            } else {
                DistanceMode::Plain
            };
            number(distance(&a, &b, mode))
        }
        "similarity" => number(similarity_with(&a, &b, &norm(&o2))),
        "translitDistance" => number(translit_distance(&a, &b)),
        "isSameName" => json!(match o2["threshold"].as_f64() {
            Some(t) => translit_distance(&a, &b) <= t,
            None => is_same_name(&a, &b),
        }),
        "isMatch" => json!(is_match_with(&a, &b, &options(&o2))),
        "findBest" => find_best_with(&a, &items(&o1), &options(&o2)).map_or(Value::Null, result),
        "search" => {
            let limit = o2["limit"].as_u64().map_or(usize::MAX, |l| l as usize);
            search_with(&a, &items(&o1), &options(&o2)).into_iter().take(limit).map(result).collect()
        }
        "highlight" | "highlightHTML" => {
            let tag = o2["tag"].as_str().unwrap_or("mark").to_owned();
            let o = HighlightOptions { fuzzy: flag(&o2, "fuzzy", true), tag, matching: options(&o2) };
            if name == "highlight" {
                highlight_with(&a, &b, &o).iter().map(|p| json!({"text": p.text, "match": p.is_match})).collect()
            } else {
                json!(highlight_html_with(&a, &b, &o))
            }
        }
        _ => panic!("{name}"),
    }
}

// نقارن الحقول المشتركة بس
fn same(got: &Value, want: &Value) -> bool {
    match (got, want) {
        (Value::Number(a), Value::Number(b)) => (a.as_f64().unwrap() - b.as_f64().unwrap()).abs() < 1e-12,
        (Value::Array(a), Value::Array(b)) => a.len() == b.len() && a.iter().zip(b).all(|(a, b)| same(a, b)),
        (Value::Object(a), Value::Object(b)) => a.iter().all(|(k, v)| same(v, b.get(k).unwrap_or(&Value::Null))),
        _ => got == want,
    }
}

#[test]
fn same_results_as_javascript() {
    let file = std::env::var("VECTORS").unwrap_or_else(|_| "../dart/test/vectors.json".into());
    let vectors: Vec<(String, Vec<Value>, Value)> =
        serde_json::from_str(&std::fs::read_to_string(file).unwrap()).unwrap();
    assert!(vectors.len() > 2000);
    let mut bad = 0;
    for (name, args, want) in &vectors {
        let got = call(name, args);
        if !same(&got, want) {
            bad += 1;
            if bad <= 5 {
                println!("{name}{}\n want {want}\n  got {got}", json!(args));
            }
        }
    }
    println!("{} cases, {bad} different", vectors.len());
    assert_eq!(bad, 0);
}
