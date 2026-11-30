export interface NormalizeOptions {
  /** إزالة التشكيل (افتراضي: true) */
  diacritics?: boolean;
  /** إزالة التطويل (افتراضي: true) */
  tatweel?: boolean;
  /** أ إ آ ٱ ← ا (افتراضي: true) */
  alef?: boolean;
  /** ة ← ه (افتراضي: true) */
  taMarbuta?: boolean;
  /** ى ← ي (افتراضي: true) */
  alefMaqsura?: boolean;
  /** ؤ ← و ، ئ ← ي (افتراضي: true) */
  hamza?: boolean;
  /** ک ← ك ، ی ← ي (افتراضي: true) */
  persian?: boolean;
  /** ٠١٢ ← 012 (افتراضي: true) */
  digits?: boolean;
  /** إزالة الرموز وعلامات الترقيم (افتراضي: true) */
  punctuation?: boolean;
  /** تصغير الحروف اللاتينية (افتراضي: true) */
  lowercase?: boolean;
  /** دمج المسافات (افتراضي: true) */
  spaces?: boolean;
  /** حذف "ال" التعريف (افتراضي: false) */
  article?: boolean;
  /** كلمات تبدأ بـ "ال" وهي مو أداة تعريف */
  keepAl?: string[];
}

export type Candidate = string | { value: string; aliases?: string[]; [key: string]: unknown };

export interface MatchOptions {
  /** عدد الأخطاء المسموحة: رقم ثابت أو دالة حسب طول الكلمة */
  tolerance?: number | ((length: number) => number);
  /** كلمات عامة ما تنقبل لوحدها إلا إذا كانت الاسم كامل */
  ignoreAlone?: string[];
  /** قبول الإجابة حتى لو طابقت أكثر من عنصر بنفس الدرجة */
  allowTies?: boolean;
  /** تجربة الإجابة كأنها انكتبت واللغة غلط في الكيبورد (افتراضي: true) */
  keyboard?: boolean;
  /** تجربة الإجابة بدون الحروف اللي قبل "ال" مثل بالرياض (افتراضي: true) */
  prefixes?: boolean;
  /** تجربة الإجابة بدون و ب ل ف في أولها بدون "ال" مثل وجدة (افتراضي: false) */
  conjunctions?: boolean;
  /** وضع الأسماء: يقبل اختلافات الكتابة بس، ويرفض محمد/محمود و منير/منيرة (افتراضي: false) */
  names?: boolean;
  normalizeOptions?: NormalizeOptions;
}

export interface MatchResult<T extends Candidate = Candidate> {
  value: string;
  item: T;
  index: number;
  /** 0 تطابق كامل، 1 الاسم داخل الإجابة، 2 الإجابة جزء من الاسم، 3+ أخطاء إملائية */
  score: number;
  exact: boolean;
  /** كيف تطابقت: 'keyboard' (الكيبورد الغلط)، 'prefix' (حرف قبل "ال")، 'transliteration' (اسم لاتيني مقابل عربي)، أو null */
  via: 'keyboard' | 'prefix' | 'transliteration' | null;
}

export interface SearchOptions {
  tolerance?: number | ((length: number) => number);
  keyboard?: boolean;
  prefixes?: boolean;
  conjunctions?: boolean;
  normalizeOptions?: NormalizeOptions;
  limit?: number;
}

export function normalize(text: unknown, options?: NormalizeOptions): string;
export function removeDiacritics(text: unknown): string;
export function removeTatweel(text: unknown): string;
export function normalizeDigits(text: unknown): string;
export function toArabicDigits(text: unknown, options?: { persian?: boolean; separators?: boolean }): string;
export function isArabic(text: unknown): boolean;
/** كم يبعد اسم مكتوب بحروف لاتينية عن اسم عربي (0 = نفس الاسم) */
export function translitDistance(latin: string, arabic: string): number;
/** هل الاسم اللاتيني هو نفس الاسم العربي؟ */
export function isSameName(latin: string, arabic: string, options?: { threshold?: number }): boolean;
export interface HighlightPart { text: string; match: boolean; }
export function highlight(text: string, query: string, options?: MatchOptions & { fuzzy?: boolean }): HighlightPart[];
export function highlightHTML(text: string, query: string, options?: MatchOptions & { fuzzy?: boolean; tag?: string }): string;
export function distance(a: string, b: string, options?: { confusable?: boolean; names?: boolean }): number;
export function fixKeyboard(text: unknown, options?: { to?: 'ar' | 'en' | 'auto' }): string;
export function areConfusable(a: string, b: string): boolean;
export function similarity(a: string, b: string, options?: NormalizeOptions): number;
export function findBest<T extends Candidate>(query: string, candidates: T[], options?: MatchOptions): MatchResult<T> | null;
export function isMatch(a: string, b: string, options?: MatchOptions): boolean;
export function search<T extends Candidate>(query: string, candidates: T[], options?: SearchOptions): Omit<MatchResult<T>, 'exact'>[];

declare const _default: {
  translitDistance: typeof translitDistance;
  isSameName: typeof isSameName;
  highlight: typeof highlight;
  toArabicDigits: typeof toArabicDigits;
  highlightHTML: typeof highlightHTML;
  normalize: typeof normalize;
  removeDiacritics: typeof removeDiacritics;
  removeTatweel: typeof removeTatweel;
  normalizeDigits: typeof normalizeDigits;
  isArabic: typeof isArabic;
  fixKeyboard: typeof fixKeyboard;
  areConfusable: typeof areConfusable;
  distance: typeof distance;
  similarity: typeof similarity;
  findBest: typeof findBest;
  isMatch: typeof isMatch;
  search: typeof search;
};
export default _default;
