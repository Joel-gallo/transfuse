// The order of right-to-left and mixed text, after Unicode's UAX #9. tools/patch-text.py puts this into the
// text code of Blood's ui package for Linux and Windows. Signs that only set a direction (LRE, RLI and such) are left out.
#define TF_N 0u   // neutral: spaces, quotes, brackets
#define TF_L 1u
#define TF_R 2u
#define TF_AL 3u  // an Arabic letter
#define TF_EN 4u  // a digit
#define TF_AN 5u  // an Arabic digit
#define TF_ES 6u  // + and -
#define TF_ET 7u  // signs beside a number, such as % and $
#define TF_CS 8u  // signs inside a number, such as . and :
#define TF_NSM 9u // marks on a letter, and signs that can't be seen

static uint8_t tf_class(uint32_t c) {
    if (c < 0x80u) {
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) return TF_L;
        if (c >= '0' && c <= '9') return TF_EN;
        if (c == '+' || c == '-') return TF_ES;
        if (c == '#' || c == '$' || c == '%') return TF_ET;
        return c == ',' || c == '.' || c == '/' || c == ':' ? TF_CS : TF_N;
    }
    if (c < 0x300u) {
        if (c == 0xA0u) return TF_CS;
        if (c == 0xB2u || c == 0xB3u || c == 0xB9u) return TF_EN;
        if ((c >= 0xA2u && c <= 0xA5u) || c == 0xB0u || c == 0xB1u) return TF_ET;
        return (c < 0xC0u && c != 0xAAu && c != 0xB5u && c != 0xBAu) || c == 0xD7u || c == 0xF7u ? TF_N : TF_L;
    }
    if (c < 0x370u) return TF_NSM;
    if (c < 0x590u) return TF_L;
    if (c < 0x600u) return (c >= 0x591u && c <= 0x5BDu) || c == 0x5BFu || c == 0x5C1u || c == 0x5C2u || c == 0x5C4u || c == 0x5C5u || c == 0x5C7u ? TF_NSM : TF_R;
    if (c < 0x7C0u) {
        if (c <= 0x605u || (c >= 0x660u && c <= 0x669u) || c == 0x66Bu || c == 0x66Cu || c == 0x6DDu) return TF_AN;
        if (c >= 0x6F0u && c <= 0x6F9u) return TF_EN;
        if (c == 0x60Cu) return TF_CS;
        if (c == 0x609u || c == 0x60Au || c == 0x66Au) return TF_ET;
        if (c == 0x606u || c == 0x607u || c == 0x60Eu || c == 0x60Fu || c == 0x6DEu || c == 0x6E9u) return TF_N;
        if ((c >= 0x610u && c <= 0x61Au) || (c >= 0x64Bu && c <= 0x65Fu) || c == 0x670u || (c >= 0x6D6u && c <= 0x6E4u) ||
            c == 0x6E7u || c == 0x6E8u || (c >= 0x6EAu && c <= 0x6EDu) || c == 0x711u || (c >= 0x730u && c <= 0x74Au) || (c >= 0x7A6u && c <= 0x7B0u)) return TF_NSM;
        return TF_AL;
    }
    if (c < 0x860u) return TF_R;
    if (c < 0x900u) return c == 0x8E2u ? TF_AN : (c >= 0x8CAu ? TF_NSM : TF_AL);
    if (c < 0x2000u) return TF_L;
    if (c < 0x2070u) {
        if (c == 0x200Eu) return TF_L;
        if (c == 0x200Fu) return TF_R;
        if ((c >= 0x200Bu && c <= 0x200Du) || (c >= 0x202Au && c <= 0x202Eu) || c >= 0x2060u) return TF_NSM;
        return c == 0x202Fu || c == 0x2044u ? TF_CS : (c >= 0x2030u && c <= 0x2034u ? TF_ET : TF_N);
    }
    if (c >= 0x20A0u && c <= 0x20CFu) return TF_ET;
    if (c >= 0x20D0u && c <= 0x20FFu) return TF_NSM;
    if ((c >= 0x2190u && c <= 0x2BFFu) || (c >= 0x3000u && c <= 0x3020u && (c < 0x3005u || c > 0x3007u))) return TF_N;
    if (c >= 0xFB1Du && c <= 0xFB4Fu) return c == 0xFB1Eu ? TF_NSM : TF_R;
    if (c >= 0xFB50u && c <= 0xFDFFu) return TF_AL;
    if ((c >= 0xFE00u && c <= 0xFE0Fu) || c == 0xFEFFu) return TF_NSM;
    if (c >= 0xFE70u && c <= 0xFEFEu) return TF_AL;
    if (c >= 0x10800u && c <= 0x10FFFu) return TF_R;
    if (c >= 0x1E800u && c <= 0x1EFFFu) return c >= 0x1EC70u ? TF_AL : TF_R;
    return c >= 0x1F000u && c <= 0x1FAFFu ? TF_N : TF_L;
}

static bool tf_is_rtl(uint32_t c) {
    uint8_t k = tf_class(c);
    return k == TF_R || k == TF_AL || k == TF_AN;
}

static uint32_t tf_closes(uint32_t c) { return c == '(' ? ')' : (c == '[' ? ']' : (c == '{' ? '}' : 0u)); }

// What a class counts as beside a neutral sign: numbers count as right-to-left there.
static uint8_t tf_side(uint8_t k) { return k == TF_L ? TF_L : (k == TF_R || k == TF_EN || k == TF_AN ? TF_R : TF_N); }

// The level of every character: even ones go to the right, odd ones to the left. The first letter with a
// direction sets that of the line, as on a Mac.
static void tf_levels(const uint32_t *cp, uint8_t *k, uint32_t n) {
    uint8_t base = TF_L;
    for (uint32_t i = 0; i < n; i++) k[i] = tf_class(cp[i]);
    for (uint32_t i = 0; i < n; i++) {
        if (k[i] == TF_L) break;
        if (k[i] == TF_R || k[i] == TF_AL) { base = TF_R; break; }
    }
    // Marks belong to their letter, and digits after an Arabic letter are Arabic.
    uint8_t strong = base;
    for (uint32_t i = 0; i < n; i++) {
        if (k[i] == TF_NSM) k[i] = i ? k[i - 1u] : base;
        if (k[i] == TF_L || k[i] == TF_R || k[i] == TF_AL) strong = k[i];
        else if (k[i] == TF_EN && strong == TF_AL) k[i] = TF_AN;
    }
    for (uint32_t i = 0; i < n; i++) if (k[i] == TF_AL) k[i] = TF_R;
    // A sign inside a number, or beside one, belongs to it.
    for (uint32_t i = 1; i + 1u < n; i++) {
        if (k[i - 1u] == k[i + 1u] && ((k[i] == TF_CS && (k[i - 1u] == TF_EN || k[i - 1u] == TF_AN)) || (k[i] == TF_ES && k[i - 1u] == TF_EN))) k[i] = k[i - 1u];
    }
    for (uint32_t i = 0; i < n;) {
        uint32_t j = i;
        while (j < n && k[j] == TF_ET) j++;
        if (j == i) { i++; continue; }
        uint8_t to = (i && k[i - 1u] == TF_EN) || (j < n && k[j] == TF_EN) ? TF_EN : TF_N;
        while (i < j) k[i++] = to;
    }
    strong = base;
    for (uint32_t i = 0; i < n; i++) {
        if (k[i] == TF_ES || k[i] == TF_CS) k[i] = TF_N;
        if (k[i] == TF_L || k[i] == TF_R) strong = k[i];
        else if (k[i] == TF_EN && strong == TF_L) k[i] = TF_L;
    }
    // Two brackets of a pair go the same way.
    uint32_t open[32], opened = 0;
    uint8_t before[32];
    strong = base;
    for (uint32_t i = 0; i < n; i++) {
        if (tf_side(k[i]) != TF_N) { strong = tf_side(k[i]); continue; }
        if (tf_closes(cp[i])) {
            if (opened < 32u) { before[opened] = strong; open[opened++] = i; }
            continue;
        }
        for (uint32_t o = opened; o-- > 0u;) {
            if (tf_closes(cp[open[o]]) != cp[i]) continue;
            bool same = false, other = false;
            for (uint32_t j = open[o] + 1u; j < i; j++) {
                uint8_t side = tf_side(k[j]);
                if (side == base) same = true; else if (side != TF_N) other = true;
            }
            if (same || other) k[open[o]] = k[i] = strong = same ? base : (before[o] != base ? before[o] : base);
            opened = o;
            break;
        }
    }
    // Other neutral signs go with the text around them if both sides agree, or else with the line.
    for (uint32_t i = 0; i < n;) {
        uint32_t j = i;
        while (j < n && k[j] == TF_N) j++;
        if (j == i) { i++; continue; }
        uint8_t l = i ? tf_side(k[i - 1u]) : base, r = j < n ? tf_side(k[j]) : base;
        while (i < j) k[i++] = l == r ? l : base;
    }
    uint8_t low = base == TF_R ? 1u : 0u;
    for (uint32_t i = 0; i < n; i++) k[i] = low ? (k[i] == TF_R ? 1u : 2u) : (k[i] == TF_L ? 0u : (k[i] == TF_R ? 1u : 2u));
    for (uint32_t i = n; i-- > 0u && (cp[i] == ' ' || cp[i] == '\t');) k[i] = low;
}

// The order in which pieces with these levels are drawn, from left to right.
static void tf_order(const uint8_t *level, uint32_t *order, uint32_t n) {
    for (uint32_t i = 0; i < n; i++) order[i] = i;
    for (uint8_t at = 2; at > 0; at--) {
        for (uint32_t i = 0; i < n;) {
            uint32_t j = i;
            while (j < n && level[order[j]] >= at) j++;
            for (uint32_t a = i, b = j; a + 1u < b; a++, b--) { uint32_t x = order[a]; order[a] = order[b - 1u]; order[b - 1u] = x; }
            i = j > i ? j : i + 1u;
        }
    }
}
