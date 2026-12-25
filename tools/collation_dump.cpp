// Writes what tools/gen_collation_locales.mjs needs of ICU 78.3's collators: the tailoring of every
// locale and type (its settings and the collation elements of what it changes of the root order), and
// the data V8 chooses the locale with (the locales Intl.Collator has, and the likely subtags and the
// distances of icu::LocaleMatcher). It reads the structures of ICU themselves, so it is compiled
// with the internal headers of its sources and linked with its libraries.
//
// It runs at development time only (tools/gen_collation_locales.sh); veslint has no ICU.
#include <bits/stdc++.h>
#define private public
#define protected public
#include "unicode/utypes.h"
#include "unicode/bytestrie.h"
#include "unicode/coll.h"
#include "unicode/localebuilder.h"
#include "unicode/localematcher.h"
#include "unicode/tblcoll.h"
#include "unicode/ucharstrie.h"
#include "unicode/udata.h"
#include "unicode/uloc.h"
#include "unicode/ures.h"
#include "charstrmap.h"
#include "collation.h"
#include "collationdata.h"
#include "collationsettings.h"
#include "collationtailoring.h"
#include "locdistance.h"
#include "loclikelysubtags.h"
#include "lsr.h"
#include "ucol_imp.h"
#include "uhash.h"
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
  UErrorCode status = U_ZERO_ERROR;
  UEnumeration *all = uloc_openAvailableByType(ULOC_AVAILABLE_WITH_LEGACY_ALIASES, &status);
  check(status, "the locales");
  const char *path = U_ICUDATA_COLL;
  while (const char *name = uenum_next(all, nullptr, &status)) {
    std::string locale = name;
    std::replace(locale.begin(), locale.end(), '_', '-');
    if (!validateResource(Locale(locale.c_str()), path) && !(locale == "nb" && validateResource(Locale("no"), path))) continue;
    out.insert(locale);
    Locale canonical = Locale::createCanonical(locale.c_str());
    if (canonical.getScript()[0] != 0) {
      std::string shorter = Locale(canonical.getLanguage(), canonical.getCountry()).getName();
      std::replace(shorter.begin(), shorter.end(), '_', '-');
      out.insert(shorter);
    }
  }
  uenum_close(all);
  return out;
}

static void trieLines(char kind, const uint8_t *bytes) {
  UErrorCode status = U_ZERO_ERROR;
  BytesTrie::Iterator it(bytes, 0, status);
  while (it.next(status)) {
    // The last character of each subtag has the high bit.
    std::string key;
    for (char c : std::string(it.getString().data(), it.getString().length())) {
      key += static_cast<char>(c & 0x7f);
      if ((c & 0x80) != 0 || c == '*') key += '/';
    }
    printf("%c %s %d\n", kind, key.c_str(), it.getValue());
  }
  check(status, "a trie");
}

static int regionIndex(const std::string &region) {
  if (isdigit(region[0])) return (10 * (region[0] - '0') + region[1] - '0') * 10 + region[2] - '0' + 1;
  return 26 * (region[0] - 'A') + region[1] - 'A' + 1001;
}

int main() {
  UErrorCode status = U_ZERO_ERROR;
  // The root: number 0.
  tailoringOf(Locale::getRoot());

  std::set<std::string> available = availableLocales();
  LocaleMatcher::Builder builder;
  Locale defaultLocale = Locale::forLanguageTag("en-US", status);
  builder.setDefaultLocale(&defaultLocale);
  for (const std::string &name : available) {
    UErrorCode tag = U_ZERO_ERROR;
    Locale l = Locale::forLanguageTag(name, tag);
    if (U_SUCCESS(tag)) builder.addSupportedLocale(l);
  }
  LocaleMatcher matcher = builder.build(status);
  check(status, "the matcher");
  printf("M %d %d\n", matcher.thresholdDistance, matcher.demotionPerDesiredLocale);
  const LocaleDistance &distance = matcher.localeDistance;
  printf("D %d %d %d %d\n", distance.defaultLanguageDistance, distance.defaultScriptDistance, distance.defaultRegionDistance, distance.minRegionDistance);

  // The locales, in the order of the matcher, with the regions that have another collation.
  std::vector<std::string> regions;
  for (const char *const *r = uloc_getISOCountries(); *r != nullptr; r++) regions.push_back(*r);
  for (int i = 0; i < 1000; i++) {
    char buffer[4];
    snprintf(buffer, sizeof buffer, "%03d", i);
    regions.push_back(buffer);
  }
  for (const char *r : {"XK", "XA", "XB", "XC", "ZZ", "QO", "EU", "EZ", "UN", "AC", "CP", "DG", "EA", "IC", "TA", "CQ", "QQ"}) regions.push_back(r);
  auto collations = [&](const Locale &base) {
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
  };
  std::set<std::string> bases;
  for (int32_t i = 0; i < matcher.supportedLSRsLength; i++) {
    const LSR &lsr = *matcher.supportedLSRs[i];
    const Locale &l = *matcher.supportedLocales[matcher.supportedIndexes[i]];
    printf("S %s %s/%s/%s %d %s/%s/%s/%s\n", l.getName(), lsr.language, lsr.script, lsr.region, lsr.flags, l.getLanguage(), l.getScript(), l.getCountry(), l.getVariant());
    std::string base = std::string(l.getLanguage()) + "/" + l.getScript();
    if (!bases.insert(base).second) continue;
    std::string script = l.getScript();
    std::string prefix = std::string(l.getLanguage()) + (script.empty() ? "" : "_" + script);
    std::string plain = collations(Locale(prefix.c_str()));
    printf("B %s - %s\n", base.c_str(), plain.c_str());
    for (const std::string &region : regions) {
      std::string own = collations(Locale((prefix + "_" + region).c_str()));
      if (own != plain) printf("B %s %s %s\n", base.c_str(), region.c_str(), own.c_str());
    }
  }
  printf("B en/ US/POSIX %s\n", collations(Locale("en_US_POSIX")).c_str());

  // Likely subtags.
  const LikelySubtags &likely = matcher.likelySubtags;
  trieLines('K', likely.trie.bytes_);
  {
    std::set<int32_t> indexes;
    BytesTrie::Iterator it(likely.trie.bytes_, 0, status);
    while (it.next(status)) indexes.insert(it.getValue());
    for (int32_t i : indexes) printf("X %d %s/%s/%s\n", i, likely.lsrs[i].language, likely.lsrs[i].script, likely.lsrs[i].region);
  }
  for (const auto &[kind, aliases] : {std::pair<char, const CharStringMap *>{'a', &likely.languageAliases}, {'r', &likely.regionAliases}}) {
    int32_t at = UHASH_FIRST;
    while (const UHashElement *e = uhash_nextElement(aliases->map, &at)) {
      printf("%c %s %s\n", kind, static_cast<const char *>(e->key.pointer), static_cast<const char *>(e->value.pointer));
    }
  }
  for (const std::string &region : regions) {
    UErrorCode error = U_ZERO_ERROR;
    StringPiece piece(region);
    if (likely.isMacroregion(piece, error)) printf("m %s\n", region.c_str());
  }
  // Distances.
  trieLines('d', distance.trie.bytes_);
  for (const std::string &region : regions) {
    if (region.size() == 3 || region.size() == 2) {
      printf("P %s %s\n", region.c_str(), distance.partitionArrays[distance.regionToPartitionsIndex[regionIndex(region)]]);
    }
  }
  for (int32_t i = 0; i < distance.paradigmLSRsLength; i++) {
    const LSR &lsr = distance.paradigmLSRs[i];
    printf("G %s/%s/%s\n", lsr.language, lsr.script, lsr.region);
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
