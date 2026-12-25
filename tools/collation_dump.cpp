// Writes what tools/gen_collation_locales.mjs needs of ICU 78.3's collators: the tailoring of every
// locale and type (its settings and the collation elements of what it changes of the root order), and
// what V8 chooses the locale with (the locales Intl.Collator has, and the likely regions). It reads the
// structures of ICU themselves, so it is compiled with the internal headers of its sources and linked
// with its libraries.
//
// It runs at development time only (tools/gen_collation_locales.sh); veslint has no ICU.
#include <bits/stdc++.h>
#define private public
#define protected public
#include "unicode/utypes.h"
#include "unicode/bytestrie.h"
#include "unicode/coll.h"
#include "unicode/locid.h"
#include "unicode/tblcoll.h"
#include "unicode/ucharstrie.h"
#include "unicode/udata.h"
#include "unicode/uloc.h"
#include "unicode/ures.h"
#include "collation.h"
#include "collationdata.h"
#include "collationsettings.h"
#include "collationtailoring.h"
#include "loclikelysubtags.h"
#include "ucol_imp.h"
#include "utrie2.h"

using namespace icu;

static void check(UErrorCode status, const std::string &what) {
  if (U_FAILURE(status)) {
    fprintf(stderr, "%s: %s\n", what.c_str(), u_errorName(status));
    exit(1);
  }
}

static std::string points(const UnicodeString &s) {
  std::string out;
  for (int32_t i = 0; i < s.length(); i = s.moveIndex32(i, 1)) {
    char buffer[16];
    snprintf(buffer, sizeof buffer, "%s%X", out.empty() ? "" : ".", s.char32At(i));
    out += buffer;
  }
  return out;
}

static UnicodeString reversed(const UnicodeString &s) {
  UnicodeString out;
  for (int32_t i = s.length(); i > 0;) {
    i = s.moveIndex32(i, -1);
    out.append(s.char32At(i));
  }
  return out;
}

// --- The tailorings. ---

// elements prints the elements of what has no context (CollationIterator::appendCEsFromCE32).
static void elements(const CollationData *d, UChar32 c, uint32_t ce32) {
  std::vector<int64_t> ces;
  if (!Collation::isSpecialCE32(ce32)) {
    ces.push_back(Collation::ceFromSimpleCE32(ce32));
  } else {
    switch (Collation::tagFromCE32(ce32)) {
      case Collation::LONG_PRIMARY_TAG:
        ces.push_back(Collation::ceFromLongPrimaryCE32(ce32));
        break;
      case Collation::LONG_SECONDARY_TAG:
        ces.push_back(Collation::ceFromLongSecondaryCE32(ce32));
        break;
      case Collation::LATIN_EXPANSION_TAG:
        ces.push_back(Collation::latinCE0FromCE32(ce32));
        ces.push_back(Collation::latinCE1FromCE32(ce32));
        break;
      case Collation::EXPANSION32_TAG:
        for (int32_t i = 0; i < Collation::lengthFromCE32(ce32); i++) {
          ces.push_back(Collation::ceFromCE32(d->ce32s[Collation::indexFromCE32(ce32) + i]));
        }
        break;
      case Collation::EXPANSION_TAG:
        for (int32_t i = 0; i < Collation::lengthFromCE32(ce32); i++) {
          ces.push_back(d->ces[Collation::indexFromCE32(ce32) + i]);
        }
        break;
      case Collation::OFFSET_TAG:
        ces.push_back(d->getCEFromOffsetCE32(c, ce32));
        break;
      case Collation::IMPLICIT_TAG:
        printf(" implicit");
        break;
      default:
        fprintf(stderr, "U+%X: tag %d\n", c, Collation::tagFromCE32(ce32));
        exit(1);
    }
  }
  for (int64_t ce : ces) printf(" %016llX", static_cast<unsigned long long>(ce));
}

// mapping prints the lines of a code point: `C cp prefix suffix elements`, `I cp value` for a digit and
// `N cp prefix` when the code point alone matches nothing in this tailoring.
static void mapping(const CollationData *d, UChar32 c, uint32_t ce32, const std::string &prefix, const std::string &suffix) {
  UErrorCode status = U_ZERO_ERROR;
  if (Collation::hasCE32Tag(ce32, Collation::DIGIT_TAG)) {
    printf("I %X %d\n", c, Collation::digitFromCE32(ce32));
    ce32 = d->ce32s[Collation::indexFromCE32(ce32)];
  } else if (Collation::hasCE32Tag(ce32, Collation::U0000_TAG)) {
    ce32 = d->ce32s[0];
  }
  if (Collation::isPrefixCE32(ce32)) {
    const char16_t *p = d->contexts + Collation::indexFromCE32(ce32);
    mapping(d, c, CollationData::readCE32(p), prefix, suffix);
    UCharsTrie::Iterator it(p + 2, 0, status);
    while (it.next(status)) mapping(d, c, static_cast<uint32_t>(it.getValue()), points(reversed(it.getString())), suffix);
    check(status, "a prefix trie");
    return;
  }
  if (Collation::isContractionCE32(ce32)) {
    const char16_t *p = d->contexts + Collation::indexFromCE32(ce32);
    if ((ce32 & Collation::CONTRACT_SINGLE_CP_NO_MATCH) != 0) printf("N %X %s\n", c, prefix.empty() ? "-" : prefix.c_str());
    mapping(d, c, CollationData::readCE32(p), prefix, suffix);
    UCharsTrie::Iterator it(p + 2, 0, status);
    while (it.next(status)) mapping(d, c, static_cast<uint32_t>(it.getValue()), prefix, points(it.getString()));
    check(status, "a contraction trie");
    return;
  }
  printf("C %X %s %s", c, prefix.empty() ? "-" : prefix.c_str(), suffix.empty() ? "-" : suffix.c_str());
  elements(d, c, ce32);
  printf("\n");
}

static void data(const CollationData *d) {
  for (UChar32 c = 0; c <= 0x10ffff; c++) {
    if (U_IS_SURROGATE(c)) continue;
    uint32_t ce32 = d->getCE32(c);
    if (ce32 == Collation::FALLBACK_CE32 || (d->base == nullptr && ce32 == Collation::UNASSIGNED_CE32)) continue;
    // A Hangul syllable has the elements of its jamo.
    if (Collation::hasCE32Tag(ce32, Collation::HANGUL_TAG)) continue;
    mapping(d, c, ce32, "", "");
  }
}

static std::map<const CollationTailoring *, int> tailorings;
static std::vector<const CollationTailoring *> tailoringList;

static int tailoringOf(const Locale &locale) {
  UErrorCode status = U_ZERO_ERROR;
  Collator *collator = Collator::createInstance(locale, status);
  check(status, locale.getName());
  const CollationTailoring *t = dynamic_cast<RuleBasedCollator *>(collator)->tailoring;
  auto found = tailorings.find(t);
  if (found != tailorings.end()) {
    delete collator;
    return found->second;
  }
  // The collator stays, and with it its tailoring.
  int n = static_cast<int>(tailoringList.size());
  tailorings[t] = n;
  tailoringList.push_back(t);
  return n;
}

// --- The locales of Intl.Collator (V8's Intl::BuildLocaleSet for the collations). ---

static bool validateResource(const Locale &locale, const char *path) {
  UErrorCode status = U_ZERO_ERROR;
  UResourceBundle *bundle = ures_open(path, locale.getName(), &status);
  bool result = bundle != nullptr && status == U_ZERO_ERROR;
  ures_close(bundle);
  if (result) return true;
  if (locale.getCountry()[0] != 0 && locale.getScript()[0] != 0) {
    return validateResource(Locale((std::string(locale.getLanguage()) + "-" + locale.getScript()).c_str()), path);
  }
  if (locale.getCountry()[0] != 0 || locale.getScript()[0] != 0) return validateResource(Locale(locale.getLanguage()), path);
  return false;
}

static std::set<std::string> availableLocales() {
  std::set<std::string> out;
  int32_t count = 0;
  const Locale *all = Collator::getAvailableLocales(count);
  const char *path = U_ICUDATA_COLL;
  for (int32_t i = 0; i < count; i++) {
    UErrorCode status = U_ZERO_ERROR;
    std::string locale = all[i].toLanguageTag<std::string>(status);
    check(status, all[i].getName());
    if (!validateResource(Locale(locale.c_str()), path) && !(locale == "nb" && validateResource(Locale("no"), path))) continue;
    out.insert(locale);
    Locale canonical = Locale::createCanonical(locale.c_str());
    if (canonical.getScript()[0] != 0) {
      std::string shorter = Locale(canonical.getLanguage(), canonical.getCountry()).getName();
      std::replace(shorter.begin(), shorter.end(), '_', '-');
      out.insert(shorter);
    }
  }
  return out;
}

// collations are the tailorings of the types of a locale (Intl::IsValidCollation).
static std::string collations(const Locale &base) {
  std::string out = "standard:" + std::to_string(tailoringOf(base));
  UErrorCode error = U_ZERO_ERROR;
  std::unique_ptr<StringEnumeration> types(Collator::getKeywordValuesForLocale("collation", base, false, error));
  check(error, "the types");
  std::map<std::string, int> sorted;
  while (const char *type = types->next(nullptr, error)) {
    if (!strcmp(type, "standard") || !strcmp(type, "search")) continue;
    Locale l = base;
    l.setKeywordValue("collation", type, error);
    check(error, type);
    sorted[uloc_toUnicodeLocaleType("co", type)] = tailoringOf(l);
  }
  for (const auto &[type, n] : sorted) out += " " + type + ":" + std::to_string(n);
  return out;
}

int main() {
  UErrorCode status = U_ZERO_ERROR;
  // The root: number 0.
  tailoringOf(Locale::getRoot());

  for (const std::string &name : availableLocales()) {
    UErrorCode tag = U_ZERO_ERROR;
    Locale l = Locale::forLanguageTag(name, tag);
    check(tag, name.c_str());
    // Where the key of the POSIX variant is, it is that of en-US.
    printf("S %s %s\n", l.getVariant()[0] == 0 ? name.c_str() : "en-US-posix", collations(l).c_str());
  }

  // The likely region of the languages and of their scripts.
  {
    const LikelySubtags *likely = LikelySubtags::getSingleton(status);
    check(status, "the likely subtags");
    std::set<std::string> names;
    BytesTrie::Iterator it(likely->trie.bytes_, 0, status);
    while (it.next(status)) {
      // The last character of each subtag has the high bit; `*` is any.
      std::vector<std::string> subtags(1);
      for (char c : std::string(it.getString().data(), it.getString().length())) {
        if (c == '*') {
          subtags.emplace_back();
          continue;
        }
        subtags.back() += static_cast<char>(c & 0x7f);
        if ((c & 0x80) != 0) subtags.emplace_back();
      }
      std::string language = subtags[0].empty() ? "und" : subtags[0];
      names.insert(language);
      if (subtags.size() > 1 && subtags[1].size() == 4) names.insert(language + "-" + subtags[1]);
    }
    check(status, "the languages");
    for (const std::string &name : names) {
      Locale l = Locale::forLanguageTag(name, status);
      l.addLikelySubtags(status);
      check(status, name.c_str());
      if (l.getCountry()[0] != 0) printf("l %s %s\n", name.c_str(), l.getCountry());
    }
  }

  for (size_t n = 0; n < tailoringList.size(); n++) {
    const CollationTailoring *t = tailoringList[n];
    const CollationSettings &s = *t->settings;
    printf("T %zu %s options=%X variableTop=%08X numeric=%08X base=%d\n", n, t->actualLocale.getName()[0] == 0 ? "root" : t->actualLocale.getName(), s.options, s.variableTop, t->data->numericPrimary, t->data->base != nullptr);
    if (s.hasReordering()) {
      // Where the difference of the lead byte changes, by the first two bytes of the primaries.
      int32_t last = 0;
      for (uint32_t p = 0; p <= 0xffff; p++) {
        uint32_t w = p << 16;
        uint32_t r;
        uint8_t b = s.reorderTable[p >> 8];
        if (b != 0 || w <= Collation::NO_CE_PRIMARY) {
          r = (static_cast<uint32_t>(b) << 24) | (w & 0xffffff);
        } else if (w >= s.minHighNoReorder) {
          r = w;
        } else {
          uint32_t q = w | 0xffff;
          const uint32_t *range = s.reorderRanges;
          while (q >= *range) range++;
          r = w + (*range << 24);
        }
        int32_t difference = static_cast<int32_t>(r >> 24) - static_cast<int32_t>(p >> 8);
        if (difference != last) printf("O %04X %d\n", p, difference);
        last = difference;
      }
    }
    if (t->data->base != nullptr || n == 0) data(t->data);
  }
  return 0;
}
