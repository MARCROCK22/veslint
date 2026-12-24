// es-module-lexer 3.0.6, changed by tools/vendor_module_lexers.mjs: do not edit. Its license:
//
// MIT License
// -----------
//
// Copyright (C) 2018-2022 Guy Bedford
//
// Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
#ifndef VESLINT_ES_MODULE_LEXER_H
#define VESLINT_ES_MODULE_LEXER_H

#include <stdint.h>

#include <stdbool.h>

#include <stddef.h>

typedef unsigned short vt_esl_char16_t;
static const vt_esl_char16_t* vt_esl_STANDARD_IMPORT = (vt_esl_char16_t*)0x1;
static const vt_esl_char16_t* vt_esl_IMPORT_META = (vt_esl_char16_t*)0x2;
static _Thread_local const vt_esl_char16_t* vt_esl_source = NULL;
enum vt_esl_ImportType {
  vt_esl_Static = 1,
  vt_esl_Dynamic = 2,
  vt_esl_ImportMeta = 3,
  vt_esl_StaticSourcePhase = 4,
  vt_esl_DynamicSourcePhase = 5,
  vt_esl_StaticDeferPhase = 6,
  vt_esl_DynamicDeferPhase = 7,
  vt_esl_StaticReexportStar = 8,
};
enum vt_esl_ImportStringFlags {
  vt_esl_SafeString = 1,
  vt_esl_TemplateRawCR = 2,
};
enum vt_esl_ExportType {
  vt_esl_Direct = 1,
  vt_esl_Reexport = 2,
  vt_esl_ReexportAll = 3,
  // Internal: an export clause with no `from`, until the module is fully lexed.
  vt_esl_Pending = 4,
};
enum vt_esl_ExportImportNameType {
  vt_esl_NamedImport = 0,
  vt_esl_DefaultImport = 1,
  vt_esl_NamespaceImport = 2,
  vt_esl_SourceImport = 3,
};
// ExportImportNameType uses bits 0-1, leaving bit 2 for type-only metadata.

#define vt_esl_TYPE_ONLY_EXPORT 4

struct vt_esl_Attribute {
  const vt_esl_char16_t* key_start;
  const vt_esl_char16_t* key_end;
  const vt_esl_char16_t* value_start;
  const vt_esl_char16_t* value_end;
  struct vt_esl_Attribute* next;
};
typedef struct vt_esl_Attribute vt_esl_Attribute;
// A ${...} substitution inside a lone dynamic-import template specifier. `end`

// is the source position just after the closing "}". The decoders replace the

// whole substitution with a single "*" glob wildcard, so they only need where

// each one ends. Recorded here (in the parser, which already disambiguates

// regex from division) so the decoders never re-tokenize the body. Glob `n` is

// a full-build-only feature; es-module-shims reads specifiers via source.slice.

struct vt_esl_TemplateSpan {
  const vt_esl_char16_t* vt_esl_end;
  struct vt_esl_TemplateSpan* next;
};
typedef struct vt_esl_TemplateSpan vt_esl_TemplateSpan;
struct vt_esl_Import {
  const vt_esl_char16_t* start;
  const vt_esl_char16_t* vt_esl_end;
  const vt_esl_char16_t* statement_start;
  const vt_esl_char16_t* statement_end;
  const vt_esl_char16_t* attr_index;
  const vt_esl_char16_t* dynamic;
  uint8_t string_flags;
  bool type_only;
  bool type_value_certain;
  enum vt_esl_ImportType import_ty;
  struct vt_esl_Attribute* attributes;
  // Top-level ${...} substitution end positions, in source order, iff the
  // argument is a lone interpolated template literal (so a non-empty list is
  // itself the "this is a glob" signal). NULL otherwise. `template_span_tail`
  // and `specifier_template_depth` are recording scratch, valid only while the
  // specifier template is open; kept per-import so a nested import(`...`) in a
  // substitution cannot corrupt an enclosing import's list.
  struct vt_esl_TemplateSpan* template_spans;
  struct vt_esl_TemplateSpan* template_span_tail;
  // Position of the specifier template's closing backtick, once seen. The
  // argument is a lone template glob iff this is the last token before ")" or
  // ",", so a concatenation (`a${x}` + b) is rejected at finalization.
  const vt_esl_char16_t* template_close;
  uint16_t specifier_template_depth;
  struct vt_esl_Import* next;
};
typedef struct vt_esl_Import vt_esl_Import;
enum vt_esl_OpenTokenState {
  vt_esl_AnyParen = 1, // (
  vt_esl_AnyBrace = 2, // {
  vt_esl_Template = 3, // `
  vt_esl_TemplateBrace = 4, // ${
  vt_esl_ImportParen = 5, // import(),
  vt_esl_ClassBrace = 6,
  vt_esl_AsyncParen = 7, // async()
  vt_esl_AnyBracket = 8, // [
};
struct vt_esl_OpenToken {
  enum vt_esl_OpenTokenState token;
  vt_esl_char16_t* vt_esl_pos;
};
typedef struct vt_esl_OpenToken vt_esl_OpenToken;
struct vt_esl_Export {
  const vt_esl_char16_t* start;
  const vt_esl_char16_t* vt_esl_end;
  const vt_esl_char16_t* local_start;
  const vt_esl_char16_t* local_end;
  const vt_esl_char16_t* statement_start;
  uint32_t import_index;
  uint8_t export_ty;
  uint8_t import_name_ty;
  // Chains the pending-export table bucket; see resolvePendingExports().
  struct vt_esl_Export* bucket_next;
  struct vt_esl_Export* next;
};
typedef struct vt_esl_Export vt_esl_Export;
static _Thread_local vt_esl_Import* vt_esl_first_import = NULL;
static _Thread_local vt_esl_Export* vt_esl_first_export = NULL;
static _Thread_local vt_esl_Import* vt_esl_import_read_head = NULL;
static _Thread_local vt_esl_Export* vt_esl_export_read_head = NULL;
static _Thread_local vt_esl_Import* vt_esl_import_write_head = NULL;
static _Thread_local vt_esl_Import* vt_esl_import_write_head_last = NULL;
static _Thread_local vt_esl_Export* vt_esl_export_write_head = NULL;
static _Thread_local const vt_esl_char16_t* vt_esl_export_statement_start = NULL;
static _Thread_local uint32_t vt_esl_import_count = 0;
static _Thread_local uint32_t vt_esl_pending_export_count = 0;
static _Thread_local bool vt_esl_has_import_bindings = false;
static _Thread_local void* vt_esl_analysis_base;
static _Thread_local void* vt_esl_analysis_head;
static _Thread_local uintptr_t vt_esl_analysis_limit;
static _Thread_local bool vt_esl_facade;
static _Thread_local bool vt_esl_hasModuleSyntax;
static _Thread_local bool vt_esl_lastSlashWasDivision;
static _Thread_local uint16_t vt_esl_openTokenDepth;
static _Thread_local vt_esl_char16_t* vt_esl_lastTokenPos;
static _Thread_local vt_esl_char16_t* vt_esl_forOfKeywordPos;
static _Thread_local vt_esl_char16_t* vt_esl_pos;
static _Thread_local vt_esl_char16_t* vt_esl_end;
static _Thread_local vt_esl_OpenToken* vt_esl_openTokenStack;
static _Thread_local uint16_t vt_esl_dynamicImportStackDepth;
static _Thread_local vt_esl_Import** vt_esl_dynamicImportStack;
static _Thread_local bool vt_esl_nextBraceIsClass;
// Memory Structure:

// -> source

// -> analysis starts after source

static _Thread_local uint32_t vt_esl_parse_error;
static _Thread_local bool vt_esl_has_error = false;
static _Thread_local uint32_t vt_esl_sourceLen = 0;
static void vt_esl_bail (uint32_t err);
// allocateSource

static const vt_esl_char16_t* vt_esl_sa (uint32_t utf16Len) {
  vt_esl_sourceLen = utf16Len;
  // ensure source is null terminated
  *(vt_esl_char16_t*)(vt_esl_source + utf16Len) = '\0';
  // asm.js reads record fields as HEAP32[ptr >> 2], so an even char16 count
  // keeps the arena 4-byte aligned from the aligned source base.
  vt_esl_analysis_base = (void*)(((uintptr_t)(vt_esl_source + utf16Len + 1) + 15) & ~(uintptr_t)15);
  vt_esl_analysis_head = vt_esl_analysis_base;
  vt_esl_first_import = NULL;
  vt_esl_import_write_head = NULL;
  vt_esl_import_read_head = NULL;
  vt_esl_first_export = NULL;
  vt_esl_export_write_head = NULL;
  vt_esl_export_read_head = NULL;
  vt_esl_import_count = 0;
  vt_esl_pending_export_count = 0;
  vt_esl_has_import_bindings = false;
  return vt_esl_source;
}
// setAnalysisLimit: the asm.js build cannot grow its heap, so the JS wrapper owns

// the arena bound and re-parses into a larger buffer when a parse reports -1.

static void vt_esl_sal (uintptr_t limit) {
  vt_esl_analysis_limit = limit;
}
static void vt_esl_bailAnalysisCapacity () {
  // Rewinding keeps every record write inside the arena. The result is discarded:
  // the wrapper sees the -1 error position and retries.
  vt_esl_analysis_head = vt_esl_analysis_base;
  vt_esl_parse_error = -1;
  vt_esl_has_error = true;
}
static inline void vt_esl_ensureAnalysisCapacity (size_t size) {
  if ((uintptr_t)vt_esl_analysis_head + size > vt_esl_analysis_limit)
    vt_esl_bailAnalysisCapacity();
}
static void vt_esl_addImport (const vt_esl_char16_t* statement_start, const vt_esl_char16_t* start, const vt_esl_char16_t* vt_esl_end, const vt_esl_char16_t* dynamic) {
  vt_esl_ensureAnalysisCapacity(sizeof(vt_esl_Import));
  vt_esl_Import* import = (vt_esl_Import*)(vt_esl_analysis_head);
  vt_esl_analysis_head = vt_esl_analysis_head + sizeof(vt_esl_Import);
  if (vt_esl_import_write_head == NULL)
    vt_esl_first_import = import;
  else
    vt_esl_import_write_head->next = import;
  vt_esl_import_write_head_last = vt_esl_import_write_head;
  vt_esl_import_write_head = import;
  import->statement_start = statement_start;
  if (dynamic == vt_esl_IMPORT_META) {
    import->statement_end = vt_esl_end;
    import->import_ty = vt_esl_ImportMeta;
  }
  else if (dynamic == vt_esl_STANDARD_IMPORT) {
    import->statement_end = vt_esl_end + 1;
    import->import_ty = vt_esl_Static;
  }
  else {
    import->statement_end = 0;
    import->import_ty = vt_esl_Dynamic;
  }
  import->start = start;
  import->vt_esl_end = vt_esl_end;
  import->attr_index = 0;
  import->dynamic = dynamic;
  import->string_flags = dynamic == vt_esl_STANDARD_IMPORT ? vt_esl_SafeString : 0;
  import->type_only = false;
  import->type_value_certain = false;
  import->attributes = NULL;
  import->template_spans = NULL;
  import->template_span_tail = NULL;
  import->template_close = NULL;
  import->specifier_template_depth = 0;
  import->next = NULL;
  vt_esl_import_count++;
  if (dynamic == vt_esl_IMPORT_META || dynamic == vt_esl_STANDARD_IMPORT)
    vt_esl_hasModuleSyntax = true;
}
static void vt_esl_addExport (const vt_esl_char16_t* start, const vt_esl_char16_t* vt_esl_end, const vt_esl_char16_t* local_start, const vt_esl_char16_t* local_end) {
  vt_esl_ensureAnalysisCapacity(sizeof(vt_esl_Export));
  vt_esl_Export* export = (vt_esl_Export*)(vt_esl_analysis_head);
  vt_esl_analysis_head = vt_esl_analysis_head + sizeof(vt_esl_Export);
  if (vt_esl_export_write_head == NULL)
    vt_esl_first_export = export;
  else
    vt_esl_export_write_head->next = export;
  vt_esl_export_write_head = export;
  export->start = start;
  export->vt_esl_end = vt_esl_end;
  export->local_start = local_start;
  export->local_end = local_end;
  export->statement_start = vt_esl_export_statement_start;
  export->import_index = -1;
  export->export_ty = vt_esl_Direct;
  export->import_name_ty = vt_esl_NamedImport;
  export->next = NULL;
  vt_esl_hasModuleSyntax = true;
}
// The last span node rt() returned. template_span_started distinguishes "not

// started" from "exhausted": once exhausted rt() stays false rather than

// reloading the first span, which would make the decoder jump backward and

// loop. rts() re-arms both for the next import.

static _Thread_local vt_esl_TemplateSpan* vt_esl_template_span_read_head;
static _Thread_local bool vt_esl_template_span_started;
static _Thread_local vt_esl_Attribute* vt_esl_attribute_read_head = NULL;
static bool vt_esl_parse ();
static void vt_esl_tryParseImportStatement ();
static bool vt_esl_tryParseExportStatement ();
static void vt_esl_readImportString (const vt_esl_char16_t* ss, vt_esl_char16_t ch, int phase_keyword);
static vt_esl_char16_t vt_esl_readExportAs (vt_esl_char16_t* startPos, vt_esl_char16_t* endPos);
static vt_esl_char16_t vt_esl_readBindingTarget (vt_esl_char16_t ch);
static void vt_esl_readBindingPattern ();
static vt_esl_char16_t vt_esl_skipExpression (bool asi, vt_esl_char16_t bindingClose);
static bool vt_esl_isValueChar (vt_esl_char16_t c);
// pos AT the start of a `type` token candidate. Returns true when it is the

// contextual `type` keyword whose follower begins an import/export clause,

// not an identifier whose prefix is "type" (typeof, typed, ...).

static inline __attribute__((always_inline)) bool vt_esl_isTsTypeKeyword (vt_esl_char16_t* vt_esl_pos);
static inline __attribute__((always_inline)) bool vt_esl_isTsInterfaceKeyword (vt_esl_char16_t* vt_esl_pos);
static inline __attribute__((always_inline)) bool vt_esl_isTsIdentifierStart (vt_esl_char16_t c);
static bool vt_esl_isTsTypePrefixKeyword (vt_esl_char16_t* start, vt_esl_char16_t* afterEnd);
static bool vt_esl_tryTsTypeDeclaration (bool bare);
static bool vt_esl_tryTsAmbientDeclaration ();
static void vt_esl_skipTsErasedTail (bool operandPending, bool commaTerminates);
static bool vt_esl_skipTsTrivia (vt_esl_char16_t ch, bool stopAtLineBreak);
static bool vt_esl_skipTsBalanced ();
static vt_esl_char16_t vt_esl_commentWhitespace (bool br);
static void vt_esl_regularExpression ();
static void vt_esl_templateString ();
static bool vt_esl_noSubstitutionTemplate ();
static void vt_esl_blockComment (bool br);
static void vt_esl_lineComment ();
static void vt_esl_stringLiteral (vt_esl_char16_t quote);
static vt_esl_char16_t vt_esl_readToWsOrPunctuator (vt_esl_char16_t ch);
static bool vt_esl_isQuote (vt_esl_char16_t ch);
static bool vt_esl_isBr (vt_esl_char16_t c);
static bool vt_esl_isWsNotBr (vt_esl_char16_t c);
static bool vt_esl_isBrOrWs (vt_esl_char16_t c);
static bool vt_esl_isBrOrWsOrPunctuator (vt_esl_char16_t c);
static bool vt_esl_isSpread (vt_esl_char16_t* c);
static bool vt_esl_isBrOrWsOrPunctuatorNotDot (vt_esl_char16_t c);
static bool vt_esl_isForHeader ();
static bool vt_esl_isDeclarationKeyword (vt_esl_char16_t* vt_esl_pos);
static bool vt_esl_readPrecedingKeyword1(vt_esl_char16_t* vt_esl_pos, vt_esl_char16_t c1);
static bool vt_esl_readPrecedingKeywordn(vt_esl_char16_t* vt_esl_pos, const vt_esl_char16_t* compare, size_t n);
static bool vt_esl_isBreakOrContinue (vt_esl_char16_t* curPos);
static bool vt_esl_keywordStart (vt_esl_char16_t* vt_esl_pos);
static bool vt_esl_isExpressionKeyword (vt_esl_char16_t* vt_esl_pos);
static bool vt_esl_isParenKeyword (vt_esl_char16_t* vt_esl_pos);
static bool vt_esl_isPunctuator (vt_esl_char16_t charCode);
static bool vt_esl_isExpressionPunctuator (vt_esl_char16_t charCode);
static bool vt_esl_isExpressionTerminator (vt_esl_char16_t* vt_esl_pos);
static void vt_esl_nextChar (vt_esl_char16_t ch);
static void vt_esl_nextCharSurrogate (vt_esl_char16_t ch);
static vt_esl_char16_t vt_esl_readChar ();
static void vt_esl_syntaxError ();
#define vt_esl_OPEN_TOKEN_STACK_SIZE 1024

#define vt_esl_DYNAMIC_IMPORT_STACK_SIZE 512

static inline __attribute__((always_inline)) bool vt_esl_pushOpenToken (enum vt_esl_OpenTokenState token, vt_esl_char16_t* tokenPos) {
  if (vt_esl_openTokenDepth == vt_esl_OPEN_TOKEN_STACK_SIZE) {
    vt_esl_syntaxError();
    return false;
  }
  vt_esl_openTokenStack[vt_esl_openTokenDepth].token = token;
  vt_esl_openTokenStack[vt_esl_openTokenDepth++].vt_esl_pos = tokenPos;
  return true;
}
// LEXER_MIN (defined via -DLEXER_MIN): stripped build for es-module-shims, which

// only consumes imports (n,s,e,ss,se,d,t,a) and exports (n,s,e,ls,le,ln). Drops

// the fields/getters/paths it never reads: export classification and origin

// analysis, the parsed attribute list (Attribute + ra/aks/ake/avs/ave), export

// statement_start/ess(), the facade f()/hasModuleSyntax ms() flags, and the

// module-only facade fast path. Without binding collection it also keeps the v2

// import-clause skip loop instead of the binding scanner.

#include <stdio.h>

#include <string.h>

// SIMD scanning is full-build only: the minimal build favors footprint

static _Thread_local bool vt_esl_template_raw_cr;
// Keep the keyword tails in one object so the fastcomp memory image is

// contiguous and build/gen-asm-in.mjs can extract it without spanning gaps.

static const vt_esl_char16_t vt_esl_KEYWORDS[] = {
  'x', 'p', 'o', 'r', 't',
  'p', 'o', 'r', 't',
  'l', 'a', 's', 's',
  'r', 'o', 'm',
  'e', 't', 'a',
  'v', 'o',
  'y', 'i', 'e',
  'd', 'e', 'l', 'e',
  'i', 'n', 's', 't', 'a', 'n',
  't', 'y',
  'r', 'e', 't', 'u', 'r',
  'd', 'e', 'b', 'u', 'g', 'g', 'e',
  'a', 'w', 'a', 'i',
  't', 'h', 'r',
  'w', 'h', 'i', 'l', 'e',
  'f', 'o', 'r',
  'i', 'f',
  'c', 'a', 't', 'c',
  'f', 'i', 'n', 'a', 'l', 'l',
  'e', 'l', 's',
  'b', 'r', 'e', 'a',
  'c', 'o', 'n', 't', 'i', 'n',
  's', 'y', 'n', 'c',
  'u', 'n', 'c', 't', 'i', 'o', 'n',
  'o', 'u', 'r', 'c', 'e',
  'e', 'f', 'e', 'r',
  ';',
  'y', 'p', 'e',
  'n', 't', 'e', 'r', 'f', 'a', 'c', 'e',
  'n', 'e', 'w',
  'k', 'e', 'y', 'o', 'f',
  'i', 'n', 'f', 'e', 'r',
  't', 'y', 'p', 'e', 'o', 'f',
  'u', 'n', 'i', 'q', 'u', 'e',
  'i', 'm', 'p', 'o', 'r', 't',
  'r', 'e', 'a', 'd', 'o', 'n', 'l', 'y',
  'a', 'b', 's', 't', 'r', 'a', 'c', 't',
  't', 'h', 'e', 'n',
  'c', 'a', 't', 'c', 'h',
  'f', 'i', 'n', 'a', 'l', 'l', 'y',
  'e', 'c', 'l', 'a', 'r', 'e',
  'x', 't', 'e', 'n', 'd', 's',
  'n', 'u', 'm',
  'a', 'm', 'e', 's', 'p', 'a', 'c', 'e',
  'o', 'n', 's', 't',
  'o', 'd', 'u', 'l', 'e',
  'e', 'q', 'u', 'i', 'r', 'e',
  'l', 'o', 'b', 'a', 'l',
  's', 'a', 't', 'i', 's', 'f', 'i', 'e', 's',
};
#define vt_esl_XPORT vt_esl_KEYWORDS

#define vt_esl_PORT (vt_esl_XPORT + 5)

#define vt_esl_LASS (vt_esl_PORT + 4)

#define vt_esl_ROM (vt_esl_LASS + 4)

#define vt_esl_ETA (vt_esl_ROM + 3)

#define vt_esl_VO (vt_esl_ETA + 3)

#define vt_esl_YIE (vt_esl_VO + 2)

#define vt_esl_DELE (vt_esl_YIE + 3)

#define vt_esl_INSTAN (vt_esl_DELE + 4)

#define vt_esl_TY (vt_esl_INSTAN + 6)

#define vt_esl_RETUR (vt_esl_TY + 2)

#define vt_esl_DEBUGGE (vt_esl_RETUR + 5)

#define vt_esl_AWAI (vt_esl_DEBUGGE + 7)

#define vt_esl_THR (vt_esl_AWAI + 4)

#define vt_esl_WHILE (vt_esl_THR + 3)

#define vt_esl_FOR (vt_esl_WHILE + 5)

#define vt_esl_IF (vt_esl_FOR + 3)

#define vt_esl_CATC (vt_esl_IF + 2)

#define vt_esl_FINALL (vt_esl_CATC + 4)

#define vt_esl_ELS (vt_esl_FINALL + 6)

#define vt_esl_BREA (vt_esl_ELS + 3)

#define vt_esl_CONTIN (vt_esl_BREA + 4)

#define vt_esl_SYNC (vt_esl_CONTIN + 6)

#define vt_esl_UNCTION (vt_esl_SYNC + 4)

#define vt_esl_OURCE (vt_esl_UNCTION + 7)

#define vt_esl_EFER (vt_esl_OURCE + 5)

// Program start and opaque declaration erasure are statement boundaries.

#define vt_esl_STATEMENT_END (vt_esl_EFER + 4)

#define vt_esl_YPE (vt_esl_STATEMENT_END + 1)

#define vt_esl_NTERFACE (vt_esl_YPE + 3)

#define vt_esl_NEW (vt_esl_NTERFACE + 8)

#define vt_esl_KEYOF (vt_esl_NEW + 3)

#define vt_esl_INFER (vt_esl_KEYOF + 5)

#define vt_esl_TYPEOF (vt_esl_INFER + 5)

#define vt_esl_UNIQUE (vt_esl_TYPEOF + 6)

#define vt_esl_IMPORT (vt_esl_UNIQUE + 6)

#define vt_esl_READONLY (vt_esl_IMPORT + 6)

#define vt_esl_ABSTRACT (vt_esl_READONLY + 8)

#define vt_esl_THEN (vt_esl_ABSTRACT + 8)

#define vt_esl_CATCH_KW (vt_esl_THEN + 4)

#define vt_esl_FINALLY_KW (vt_esl_CATCH_KW + 5)

#define vt_esl_ECLARE (vt_esl_FINALLY_KW + 7)

#define vt_esl_XTENDS (vt_esl_ECLARE + 6)

#define vt_esl_NUM (vt_esl_XTENDS + 6)

#define vt_esl_AMESPACE (vt_esl_NUM + 3)

#define vt_esl_ONST (vt_esl_AMESPACE + 8)

#define vt_esl_ODULE (vt_esl_ONST + 4)

#define vt_esl_EQUIRE (vt_esl_ODULE + 5)

#define vt_esl_LOBAL (vt_esl_EQUIRE + 6)

#define vt_esl_SATISFIES (vt_esl_LOBAL + 5)

#define vt_esl_TS_EXPORT_BINDING_INITIALIZER ((uint32_t)-1)

// Zero is inactive; one is a top-level annotation and larger values are its

// nested generic depth. UINT32_MAX denotes the initializer after an annotation.

static _Thread_local uint32_t vt_esl_tsExportBindingDepth;
static _Thread_local vt_esl_char16_t* vt_esl_tsTypeAngleEnd;
static _Thread_local vt_esl_char16_t* vt_esl_tsExportInitializerStart;
static _Thread_local bool vt_esl_tsPostfixNonNull;
static _Thread_local vt_esl_char16_t* vt_esl_tsTypeParameterKeywordEnd;
static void vt_esl_resumeTsExportBindingList ();
static bool vt_esl_isTsExportBindingSeparator (vt_esl_char16_t** tsTypeAngleCandidate);
static bool vt_esl_isTsTypeAnglePrefixContinuation (
  vt_esl_char16_t* start, vt_esl_char16_t* afterEnd, vt_esl_char16_t* operand, vt_esl_char16_t* comma
) __attribute__((noinline));
static bool vt_esl_isTsBindingPatternSeparator (vt_esl_char16_t close);
static bool vt_esl_isTsTypeParameterPrefixKeyword ();
static bool vt_esl_isTsCallableTypePrefixKeyword ();
static bool vt_esl_isTsAsyncKeyword ();
static bool vt_esl_isTsArrowAfterTypeParameters ();
static void vt_esl_scanTsTypeAngle (bool arrowPrefix) __attribute__((noinline));
static void vt_esl_resolveTsTypeAngleCandidate (vt_esl_char16_t* candidate);
static _Thread_local vt_esl_Export** vt_esl_export_buckets;
static _Thread_local uint32_t vt_esl_export_bucket_count;
static _Thread_local uint32_t vt_esl_export_bucket_mask;
static int vt_esl_skipBracedEscape ();
static void vt_esl_resolvePendingExports ();
static inline __attribute__((always_inline)) bool vt_esl_isIdentifierCodeUnit (vt_esl_char16_t ch) {
  return ch >= '0' && ch <= '9' ||
         ch >= 'A' && ch <= 'Z' ||
         ch >= 'a' && ch <= 'z' ||
         ch == '_' || ch == '$' || ch == '\\' || ch >= 128;
}
// Consumes a `\u{...}` identifier escape at a '\\' on pos, leaving pos on the

// closing '}'. Returns 0 when this is not a braced escape, 1 after skipping it,

// and -1 when it never terminates.

static int vt_esl_skipBracedEscape () {
  if (vt_esl_pos + 2 > vt_esl_end || *(vt_esl_pos + 1) != 'u' || *(vt_esl_pos + 2) != '{')
    return 0;
  vt_esl_pos += 3;
  while (vt_esl_pos <= vt_esl_end && *vt_esl_pos != '}')
    vt_esl_pos++;
  return vt_esl_pos > vt_esl_end ? -1 : 1;
}
static vt_esl_char16_t vt_esl_readImportName (vt_esl_char16_t ch) {
  // isBrOrWs excludes U+00A0, which is ES whitespace but passes the >= 128
  // identifier test.
  while (vt_esl_isIdentifierCodeUnit(ch) && !vt_esl_isBrOrWs(ch)) {
    if (ch == '\\' && vt_esl_skipBracedEscape() < 0)
      return '\0';
    ch = *(++vt_esl_pos);
  }
  return ch;
}
static uint32_t vt_esl_identifierNameHash (const vt_esl_char16_t* start, const vt_esl_char16_t* identifier_end);
static vt_esl_char16_t vt_esl_readImportClause (uint32_t import_index, bool type_only_statement);
static void vt_esl_collectStaticImportBindings (
  vt_esl_char16_t ch,
  int phase_keyword,
  uint32_t import_index,
  bool type_only_statement
);
// True when the last token cannot end an operand, so the token at pos starts

// a new one: a `/` here is a regular expression and (in TS) a `!` is a prefix

// operator rather than a postfix non-null assertion. Outlined: it is reached

// from two consumeToken cases and inlining it twice per copy costs code size.

static bool vt_esl_lastTokenEndsExpression () __attribute__((noinline));
static bool vt_esl_lastTokenEndsExpression () {
  vt_esl_char16_t lastToken = *vt_esl_lastTokenPos;
  if (vt_esl_isExpressionPunctuator(lastToken) &&
      !(lastToken == '.' && (*(vt_esl_lastTokenPos - 1) >= '0' && *(vt_esl_lastTokenPos - 1) <= '9')) &&
      !(lastToken == '+' && *(vt_esl_lastTokenPos - 1) == '+') && !(lastToken == '-' && *(vt_esl_lastTokenPos - 1) == '-')
      // `a! / 2`: a postfix non-null assertion ends an operand (#262).
      && !(lastToken == '!' && vt_esl_tsPostfixNonNull)
      ||
      lastToken == ')' && vt_esl_isParenKeyword(vt_esl_openTokenStack[vt_esl_openTokenDepth].vt_esl_pos) ||
      vt_esl_lastTokenPos == vt_esl_forOfKeywordPos ||
      lastToken == '}' && (vt_esl_isExpressionTerminator(vt_esl_openTokenStack[vt_esl_openTokenDepth].vt_esl_pos) || vt_esl_openTokenStack[vt_esl_openTokenDepth].token == vt_esl_ClassBrace) ||
      vt_esl_isExpressionKeyword(vt_esl_lastTokenPos) ||
      lastToken == '/' && vt_esl_lastSlashWasDivision ||
      !lastToken ||
      vt_esl_export_write_head != NULL && vt_esl_lastTokenPos >= vt_esl_export_write_head->start && vt_esl_lastTokenPos <= vt_esl_export_write_head->vt_esl_end)
    return true;
  // `break label` / `continue label`: the label ends the statement.
  vt_esl_char16_t* tokenPos = vt_esl_lastTokenPos;
  while (tokenPos > vt_esl_source && !vt_esl_isBrOrWsOrPunctuatorNotDot(*(--tokenPos)));
  if (!vt_esl_isWsNotBr(*tokenPos))
    return false;
  while (tokenPos > vt_esl_source && vt_esl_isWsNotBr(*(--tokenPos)));
  return vt_esl_isBreakOrContinue(tokenPos);
}
// Division / regex ambiguity + comment dispatch, shared so skipExpression

// resolves '/' with the exact main-loop logic. Returns true for a comment

// (caller must not update lastTokenPos).

static inline __attribute__((always_inline)) bool vt_esl_handleSlash () {
  vt_esl_char16_t next_ch = *(vt_esl_pos + 1);
  if (next_ch == '/') { vt_esl_lineComment(); return true; }
  if (next_ch == '*') { vt_esl_blockComment(true); return true; }
  if (vt_esl_lastTokenEndsExpression()) {
    vt_esl_regularExpression();
    vt_esl_lastSlashWasDivision = false;
  }
  else {
    vt_esl_lastSlashWasDivision = true;
  }
  return false;
}
static inline __attribute__((always_inline)) bool vt_esl_isTokenRunChar (vt_esl_char16_t ch) {
  // Fold ASCII case; NBSP is the only non-ASCII whitespace recognized here.
  return (vt_esl_char16_t)((ch | 32) - 'a') < 26 || (vt_esl_char16_t)(ch - '0') < 10 ||
    ch == '$' || ch == '_' || ch == '\\' || (ch > 127 && ch != 160);
}
static inline __attribute__((always_inline)) bool vt_esl_isTokenValue (vt_esl_char16_t ch) {
  return ch == '/' ? !vt_esl_lastSlashWasDivision
    : vt_esl_isValueChar(ch) || ch == ')' || ch == ']' || ch == '}' || ch == '\'' || ch == '"' || ch == '`';
}
static bool vt_esl_expressionContinuesAfterLineBreak (vt_esl_char16_t ch) {
  if (ch == '+' || ch == '-')
    return *(vt_esl_pos + 1) != ch;
  if (ch == '!')
    return *(vt_esl_pos + 1) == '=';
  if (ch == '(' || ch == '[' || ch == '`' || ch == '?' || ch == ':' || ch == '.')
    return true;
  if (ch == '*' || ch == '/' || ch == '%' || ch == '&' || ch == '|' || ch == '^' ||
      ch == '<' || ch == '>' || ch == '=')
    return true;
  if (ch != 'i')
    return false;
  return *(vt_esl_pos + 1) == 'n' && vt_esl_isBrOrWsOrPunctuatorNotDot(*(vt_esl_pos + 2)) ||
    memcmp(vt_esl_pos, vt_esl_INSTAN, 6 * 2) == 0 && *(vt_esl_pos + 6) == 'c' && *(vt_esl_pos + 7) == 'e' &&
      *(vt_esl_pos + 8) == 'o' && *(vt_esl_pos + 9) == 'f' &&
      vt_esl_isBrOrWsOrPunctuatorNotDot(*(vt_esl_pos + 10));
}
static bool vt_esl_tsTypeOperandPending () {
  if (vt_esl_openTokenDepth > 0 || vt_esl_tsExportBindingDepth > 1 && vt_esl_tsExportBindingDepth != vt_esl_TS_EXPORT_BINDING_INITIALIZER)
    return true;
  vt_esl_char16_t ch = *vt_esl_lastTokenPos;
  if (ch == '<' || ch == '|' || ch == '&' || ch == '?' || ch == ':' || ch == '.' || ch == '=' || ch == ',')
    return true;
  if (ch == '>' && *(vt_esl_lastTokenPos - 1) == '=')
    return true;
  if (!vt_esl_isTokenRunChar(ch))
    return false;
  vt_esl_char16_t* tokenStart = vt_esl_lastTokenPos;
  while (tokenStart > vt_esl_source && vt_esl_isTokenRunChar(*(tokenStart - 1)))
    tokenStart--;
  if (vt_esl_isTsTypePrefixKeyword(tokenStart, vt_esl_lastTokenPos + 1))
    return true;
  return vt_esl_lastTokenPos - tokenStart == 6 && *tokenStart == 'e' &&
    memcmp(tokenStart + 1, vt_esl_XTENDS, 6 * 2) == 0;
}
static bool vt_esl_continuesTsTypeAfterLineBreak (vt_esl_char16_t ch) {
  if (ch == ',' || ch == '<' || ch == '[' || ch == '|' || ch == '&' || ch == '?' || ch == ':' || ch == '.')
    return true;
  if (ch == '=')
    return true;
  return ch == 'e' && memcmp(vt_esl_pos + 1, vt_esl_XTENDS, 6 * 2) == 0 &&
    vt_esl_isBrOrWsOrPunctuatorNotDot(*(vt_esl_pos + 7));
}
static void vt_esl_resolveTsExportBindingLineBreak (vt_esl_char16_t* lookahead) {
  if (vt_esl_openTokenDepth > 0)
    return;
  vt_esl_char16_t* savePos = vt_esl_pos;
  vt_esl_pos = lookahead;
  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
  // The '>' a separator lookahead stopped at closes a type argument list, which
  // completes a value.
  bool keep = vt_esl_tsExportBindingDepth == vt_esl_TS_EXPORT_BINDING_INITIALIZER
    ? vt_esl_tsTypeAngleEnd != NULL && lookahead < vt_esl_tsTypeAngleEnd ||
      !vt_esl_isTokenValue(*vt_esl_lastTokenPos) && !(*vt_esl_lastTokenPos == '>' && vt_esl_lastTokenPos == vt_esl_tsTypeAngleEnd) ||
      ch == ',' || vt_esl_expressionContinuesAfterLineBreak(ch)
    : vt_esl_tsTypeOperandPending() || vt_esl_continuesTsTypeAfterLineBreak(ch);
  if (!keep)
    vt_esl_tsExportBindingDepth = 0;
  vt_esl_pos = savePos;
}
// At dynamic-import finalization: keep the recorded ${...} spans only when the

// specifier template's closing backtick was the last token of the argument, so

// its non-empty list means "lone template glob". A concatenation (`a${x}` + b)

// or a trailing operator recorded spans for its first template but does not end

// on that backtick, so its list is dropped and the decoders report undefined.

// No-op in the minimal build, which never records or reads a glob.

static inline __attribute__((always_inline)) void vt_esl_dropUncommittedGlob (vt_esl_Import* import) {
  if (import->template_close != import->vt_esl_end - 1)
    import->template_spans = NULL;
}
static inline __attribute__((always_inline)) bool vt_esl_isPromiseMember (const vt_esl_char16_t* s, size_t len) {
  return len == 4 && memcmp(s, vt_esl_THEN, 4 * 2) == 0 ||
         len == 5 && memcmp(s, vt_esl_CATCH_KW, 5 * 2) == 0 ||
         len == 7 && memcmp(s, vt_esl_FINALLY_KW, 7 * 2) == 0;
}
// A promise has no members besides then / catch / finally, so a qualified

// (`import('m').T`) or indexed (`import('m')['x']`) access on a dynamic import

// never dereferences in real JS and marks a type-position `import()` type.

// Called at the closing paren; a pure peek, so pos is restored.

static void vt_esl_classifyDynamicImportMember (vt_esl_Import* impt) {
  if (impt->type_only || impt->type_value_certain)
    return;
  vt_esl_char16_t* savePos = vt_esl_pos;
  vt_esl_pos++;
  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
  bool type_only = false;
  if (ch == '[') {
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
    if (vt_esl_isQuote(ch)) {
      vt_esl_char16_t* s = vt_esl_pos + 1;
      vt_esl_char16_t* p = s;
      while (p <= vt_esl_end && vt_esl_isIdentifierCodeUnit(*p) && !vt_esl_isBrOrWs(*p) && *p != '\\') p++;
      if (*p == ch) {
        vt_esl_pos = p + 1;
        if (vt_esl_commentWhitespace(true) == ']')
          type_only = !vt_esl_isPromiseMember(s, p - s);
      }
    }
  }
  else if (ch == '.') {
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
    vt_esl_char16_t* s = vt_esl_pos;
    vt_esl_char16_t* p = s;
    while (p <= vt_esl_end && vt_esl_isIdentifierCodeUnit(*p) && !vt_esl_isBrOrWs(*p) && *p != '\\') p++;
    type_only = p != s && *p != '\\' && !vt_esl_isPromiseMember(s, p - s);
  }
  vt_esl_pos = savePos;
  impt->type_only = type_only;
}
// Consume one token at the current ch/pos, updating the global tokenizer state.

// The single source of tokenization: the main loop and skipExpression both call

// it, so the regex/keyword/import rules never diverge. Comments do not advance

// lastTokenPos. Returns false on a syntax error so the caller can early-exit;

// always_inline lets that fold into the hot loop without a per-token has_error

// load (the comment flag, not an early `return`, keeps the fast-path shape).

static inline __attribute__((always_inline)) bool vt_esl_consumeToken (
    vt_esl_char16_t ch, bool tsTypeAngleScan, vt_esl_char16_t** tsTypeAngleCandidate) {
  bool isComment = false;
  switch (ch) {
    case 'e':
      if (vt_esl_openTokenDepth == 0 && vt_esl_keywordStart(vt_esl_pos) && memcmp(vt_esl_pos + 1, vt_esl_XPORT, 5 * 2) == 0) {
        if (vt_esl_tryParseExportStatement()) {
          vt_esl_lastTokenPos = (vt_esl_char16_t*)vt_esl_STATEMENT_END;
          return true;
        }
        break;
      }
      goto skipTokenRun;
    case 'i':
      if (*(vt_esl_pos + 1) == 'm' && vt_esl_keywordStart(vt_esl_pos) && memcmp(vt_esl_pos + 2, vt_esl_PORT, 4 * 2) == 0) {
        vt_esl_tryParseImportStatement();
        break;
      }
      // Bare `interface Foo { ... }` (no `export`): skip it opaquely so a
      // member type like `m(): import('m')` is not lexed as a runtime edge. The
      // `n` pre-check keeps `if` / `in` / `instanceof` off the memcmp path.
      else if (*(vt_esl_pos + 1) == 'n' && vt_esl_keywordStart(vt_esl_pos) && vt_esl_tryTsTypeDeclaration(true)) {
        vt_esl_lastTokenPos = (vt_esl_char16_t*)vt_esl_STATEMENT_END;
        return true;
      }
      goto skipTokenRun;
    case 'c':
      if (*(vt_esl_pos + 1) == 'l' && vt_esl_keywordStart(vt_esl_pos) && memcmp(vt_esl_pos + 2, vt_esl_LASS + 1, 3 * 2) == 0 &&
          vt_esl_isBrOrWsOrPunctuatorNotDot(*(vt_esl_pos + 5)))
        vt_esl_tsTypeParameterKeywordEnd = vt_esl_pos + 5;
      if (*(vt_esl_pos + 1) == 'l' && vt_esl_keywordStart(vt_esl_pos) && memcmp(vt_esl_pos + 2, vt_esl_LASS + 1, 3 * 2) == 0 && vt_esl_isBrOrWs(*(vt_esl_pos + 5)))
        vt_esl_nextBraceIsClass = true;
      goto skipTokenRun;
    case 'f':
      if (*(vt_esl_pos + 1) == 'u' && vt_esl_keywordStart(vt_esl_pos) && memcmp(vt_esl_pos + 2, vt_esl_UNCTION + 1, 6 * 2) == 0 &&
          vt_esl_isBrOrWsOrPunctuatorNotDot(*(vt_esl_pos + 8)))
        vt_esl_tsTypeParameterKeywordEnd = vt_esl_pos + 8;
      goto skipTokenRun;
    case 't':
      // Bare `type Foo = ...` (no `export`): skip the erased RHS so a buried
      // `import('m')` type records no runtime edge. tryTsTypeDeclaration only
      // commits when it is really `type <name> =`. The `y` pre-check keeps
      // `this` / `throw` / `try` / `typeof` off that path.
      if (*(vt_esl_pos + 1) == 'y' && vt_esl_keywordStart(vt_esl_pos) && vt_esl_tryTsTypeDeclaration(true)) {
        vt_esl_lastTokenPos = (vt_esl_char16_t*)vt_esl_STATEMENT_END;
        return true;
      }
      goto skipTokenRun;
    case 'd':
      // Bare `declare ...` (no `export`): the ambient declaration is erased
      // whole so an `import('m')` type inside it records no runtime edge.
      if (*(vt_esl_pos + 1) == 'e' && vt_esl_keywordStart(vt_esl_pos) && vt_esl_tryTsAmbientDeclaration()) {
        vt_esl_lastTokenPos = (vt_esl_char16_t*)vt_esl_STATEMENT_END;
        return true;
      }
      goto skipTokenRun;
    case 'o':
      // An `of` in operator position of a for header is the for-of keyword,
      // so a following `/` is a regex. Anywhere else it is an identifier.
      if (*(vt_esl_pos + 1) == 'f' && !vt_esl_isTokenRunChar(*(vt_esl_pos + 2)) && vt_esl_isForHeader() &&
          !vt_esl_lastTokenEndsExpression() && !vt_esl_isDeclarationKeyword(vt_esl_lastTokenPos))
        vt_esl_forOfKeywordPos = vt_esl_pos + 1;
      goto skipTokenRun;
    case '(':
      if (!vt_esl_pushOpenToken(vt_esl_AnyParen, vt_esl_lastTokenPos))
        return false;
      break;
    case '[':
      if (!vt_esl_pushOpenToken(vt_esl_AnyBracket, vt_esl_lastTokenPos))
        return false;
      break;
    case '!':
      // Unlike division, a postfix assertion cannot cross a line break.
      // `!=` and `!==` never contain a postfix assertion.
      vt_esl_tsPostfixNonNull = *(vt_esl_pos + 1) != '=' && !vt_esl_lastTokenEndsExpression();
      if (vt_esl_tsPostfixNonNull) {
        vt_esl_char16_t* triviaPos = vt_esl_pos;
        while (triviaPos > vt_esl_lastTokenPos) {
          vt_esl_char16_t trivia = *(--triviaPos);
          if (vt_esl_isBr(trivia) || trivia == 0x2028 || trivia == 0x2029) {
            vt_esl_tsPostfixNonNull = false;
            break;
          }
        }
      }
      break;
    case '<':
      if (vt_esl_tsExportBindingDepth != 0 && vt_esl_tsExportBindingDepth != vt_esl_TS_EXPORT_BINDING_INITIALIZER) {
        vt_esl_tsExportBindingDepth++;
      } else if (vt_esl_tsExportBindingDepth == vt_esl_TS_EXPORT_BINDING_INITIALIZER || tsTypeAngleScan) {
        bool consecutiveAngle = *(vt_esl_pos - 1) == '<';
        if (consecutiveAngle) {
          // Resolve this only if a comma can affect binding parsing. Ordinary
          // left shifts otherwise retain the tokenizer fast path.
          *tsTypeAngleCandidate = vt_esl_pos;
        } else {
          // `x++ <`, `x-- <` and the non-null `x! <` end an operand, so the
          // `<` is a comparison; every other operator precedes a type.
          bool postfixOperator = (*vt_esl_lastTokenPos == '+' || *vt_esl_lastTokenPos == '-') && *(vt_esl_lastTokenPos - 1) == *vt_esl_lastTokenPos ||
            *vt_esl_lastTokenPos == '!' && vt_esl_tsPostfixNonNull;
          bool typeParameterPrefix = !vt_esl_isTokenValue(*vt_esl_lastTokenPos) && !postfixOperator || vt_esl_isTsTypeParameterPrefixKeyword();
          bool arrowPrefix = !typeParameterPrefix &&
            (vt_esl_isTsAsyncKeyword() || vt_esl_isTsCallableTypePrefixKeyword());
          if (!typeParameterPrefix && !arrowPrefix)
            break;
          vt_esl_scanTsTypeAngle(arrowPrefix);
        }
      }
      break;
    case '>':
      if (vt_esl_tsExportBindingDepth > 1 && vt_esl_tsExportBindingDepth != vt_esl_TS_EXPORT_BINDING_INITIALIZER && *(vt_esl_pos - 1) != '=')
        vt_esl_tsExportBindingDepth--;
      break;
    case '=':
      if (vt_esl_tsExportBindingDepth == 1 && vt_esl_openTokenDepth == 0 && *(vt_esl_pos + 1) != '>') {
        vt_esl_tsExportBindingDepth = vt_esl_TS_EXPORT_BINDING_INITIALIZER;
        vt_esl_tsExportInitializerStart = vt_esl_pos;
      }
      break;
    case ']':
      if (vt_esl_openTokenDepth == 0) return vt_esl_syntaxError(), false;
      vt_esl_openTokenDepth--;
      break;
    case ',':
      if (vt_esl_dynamicImportStackDepth > 0 && vt_esl_openTokenDepth > 0 && vt_esl_openTokenStack[vt_esl_openTokenDepth - 1].token == vt_esl_ImportParen) {
        vt_esl_Import* cur_dynamic_import = vt_esl_dynamicImportStack[vt_esl_dynamicImportStackDepth - 1];
        if (cur_dynamic_import->vt_esl_end == 0) {
          cur_dynamic_import->vt_esl_end = vt_esl_lastTokenPos + 1;
          vt_esl_dropUncommittedGlob(cur_dynamic_import);
          vt_esl_pos++;
          ch = vt_esl_commentWhitespace(true);
          cur_dynamic_import->attr_index = vt_esl_pos;
          vt_esl_pos--;
        }
      }
      else if (vt_esl_openTokenDepth == 0 && (vt_esl_tsExportBindingDepth == 1 ||
          vt_esl_tsExportBindingDepth == vt_esl_TS_EXPORT_BINDING_INITIALIZER &&
          vt_esl_isTsExportBindingSeparator(tsTypeAngleCandidate))) {
        vt_esl_resumeTsExportBindingList();
      }
      break;
    case ';':
      if (vt_esl_tsExportBindingDepth != 0 && vt_esl_openTokenDepth == 0) {
        vt_esl_tsExportBindingDepth = 0;
        *tsTypeAngleCandidate = NULL;
      }
      break;
    case ')':
      if (vt_esl_openTokenDepth == 0) return vt_esl_syntaxError(), false;
      vt_esl_openTokenDepth--;
      if (vt_esl_dynamicImportStackDepth > 0 && vt_esl_openTokenStack[vt_esl_openTokenDepth].token == vt_esl_ImportParen) {
        vt_esl_Import* cur_dynamic_import = vt_esl_dynamicImportStack[vt_esl_dynamicImportStackDepth - 1];
        if (cur_dynamic_import->vt_esl_end == 0) {
          cur_dynamic_import->vt_esl_end = vt_esl_lastTokenPos + 1;
          vt_esl_dropUncommittedGlob(cur_dynamic_import);
        }
        cur_dynamic_import->statement_end = vt_esl_pos + 1;
        vt_esl_classifyDynamicImportMember(cur_dynamic_import);
        vt_esl_dynamicImportStackDepth--;
      }
      break;
    case '{':
      // dynamic import followed by { is not a dynamic import (so remove)
      // this is a sneaky way to get around { import () {} } v { import () }
      // block / object ambiguity without a parser (assuming source is valid)
      // statement_end (the char after the closing paren) identifies that paren;
      // end is moved before the first comma for import(a, b), so it can't be used here
      if (*vt_esl_lastTokenPos == ')' && vt_esl_import_write_head && vt_esl_import_write_head->statement_end == vt_esl_lastTokenPos + 1) {
        vt_esl_import_write_head = vt_esl_import_write_head_last;
        if (vt_esl_import_write_head)
          vt_esl_import_write_head->next = NULL;
        else
          vt_esl_first_import = NULL;
        vt_esl_import_count--;
      }
      if (!vt_esl_pushOpenToken(vt_esl_nextBraceIsClass ? vt_esl_ClassBrace : vt_esl_AnyBrace, vt_esl_lastTokenPos))
        return false;
      vt_esl_nextBraceIsClass = false;
      break;
    case '}':
      if (vt_esl_openTokenDepth == 0) return vt_esl_syntaxError(), false;
      if (vt_esl_openTokenStack[--vt_esl_openTokenDepth].token == vt_esl_TemplateBrace) {
        // A top-level ${...} of an open dynamic import's specifier template just
        // closed: record the position after "}" so the decoders splice a "*".
        // The top import is the innermost, so a nested import's substitutions
        // record against the nested entry, never this one.
        if (vt_esl_dynamicImportStackDepth > 0) {
          vt_esl_Import* cur_dynamic_import = vt_esl_dynamicImportStack[vt_esl_dynamicImportStackDepth - 1];
          if (cur_dynamic_import->specifier_template_depth == vt_esl_openTokenDepth) {
            vt_esl_ensureAnalysisCapacity(sizeof(vt_esl_TemplateSpan));
            vt_esl_TemplateSpan* span = (vt_esl_TemplateSpan*)(vt_esl_analysis_head);
            vt_esl_analysis_head = vt_esl_analysis_head + sizeof(vt_esl_TemplateSpan);
            span->vt_esl_end = vt_esl_pos + 1;
            span->next = NULL;
            if (cur_dynamic_import->template_span_tail == NULL)
              cur_dynamic_import->template_spans = span;
            else
              cur_dynamic_import->template_span_tail->next = span;
            cur_dynamic_import->template_span_tail = span;
          }
        }
        vt_esl_templateString();
      }
      break;
    case '\'':
    case '"':
      vt_esl_stringLiteral(ch);
      break;
    case '\\': {
      vt_esl_char16_t* escapePos = vt_esl_pos;
      int escape = vt_esl_skipBracedEscape();
      // A plain `\uXXXX` escape is part of the identifier run.
      if (escape == 0)
        goto skipTokenRun;
      if (escape < 0)
        return vt_esl_syntaxError(), false;
      // The escape is one identifier token, so its braces are not brace tokens.
      vt_esl_lastTokenPos = escapePos;
      return true;
    }
    case '/': {
      vt_esl_char16_t* commentStart = vt_esl_pos;
      isComment = vt_esl_handleSlash();
      if (isComment && vt_esl_tsExportBindingDepth != 0 && vt_esl_openTokenDepth == 0) {
        for (vt_esl_char16_t* commentPos = commentStart; commentPos <= vt_esl_pos; commentPos++) {
          if (vt_esl_isBr(*commentPos)) {
            vt_esl_resolveTsExportBindingLineBreak(vt_esl_isBr(*vt_esl_pos) ? vt_esl_pos : vt_esl_pos + 1);
            if (vt_esl_tsExportBindingDepth == 0)
              *tsTypeAngleCandidate = NULL;
            break;
          }
        }
      }
      break;
    }
    case '`':
      // A backtick that opens an active dynamic import's argument (its recorded
      // specifier start, so leading whitespace/comments don't matter) opens the
      // specifier template: mark this import so its top-level ${...} spans are
      // recorded for globbing (see struct TemplateSpan). Per-import, so a nested
      // import(`...`) in a substitution records against its own entry and never
      // corrupts an enclosing import.
      if (vt_esl_dynamicImportStackDepth > 0 &&
          vt_esl_dynamicImportStack[vt_esl_dynamicImportStackDepth - 1]->vt_esl_end == 0 &&
          vt_esl_dynamicImportStack[vt_esl_dynamicImportStackDepth - 1]->start == vt_esl_pos)
        vt_esl_dynamicImportStack[vt_esl_dynamicImportStackDepth - 1]->specifier_template_depth = vt_esl_openTokenDepth + 1;
      if (!vt_esl_pushOpenToken(vt_esl_Template, vt_esl_lastTokenPos))
        return false;
      vt_esl_templateString();
      break;
    default:
      if (!vt_esl_isTokenRunChar(ch))
        break;
    skipTokenRun:
      while (vt_esl_isTokenRunChar(*(vt_esl_pos + 1))) vt_esl_pos++;
  }
  if (!isComment)
    vt_esl_lastTokenPos = vt_esl_pos;
  return true;
}
// Note: parsing is based on the _assumption_ that the source is already valid

static bool vt_esl_parse () {
  // stack allocations
  // these are done here to avoid data section \0\0\0 repetition bloat
  // (while gzip fixes this, still better to have ~10KiB ungzipped over ~20KiB)
  vt_esl_OpenToken openTokenStack_[vt_esl_OPEN_TOKEN_STACK_SIZE];
  vt_esl_Import* dynamicImportStack_[vt_esl_DYNAMIC_IMPORT_STACK_SIZE];
  vt_esl_char16_t* tsTypeAngleCandidate = NULL;

  vt_esl_facade = true;
  vt_esl_hasModuleSyntax = false;
  vt_esl_dynamicImportStackDepth = 0;
  vt_esl_openTokenDepth = 0;
  vt_esl_lastTokenPos = (vt_esl_char16_t*)vt_esl_STATEMENT_END;
  vt_esl_lastSlashWasDivision = false;
  vt_esl_forOfKeywordPos = NULL;
  vt_esl_tsExportBindingDepth = 0;
  vt_esl_tsTypeAngleEnd = NULL;
  vt_esl_tsExportInitializerStart = NULL;
  vt_esl_tsPostfixNonNull = false;
  vt_esl_tsTypeParameterKeywordEnd = NULL;
  vt_esl_parse_error = 0;
  vt_esl_has_error = false;
  vt_esl_openTokenStack = &openTokenStack_[0];
  vt_esl_dynamicImportStack = &dynamicImportStack_[0];
  vt_esl_nextBraceIsClass = false;

  vt_esl_pos = (vt_esl_char16_t*)(vt_esl_source - 1);
  vt_esl_char16_t ch = '\0';
  vt_esl_end = vt_esl_pos + vt_esl_sourceLen;

  // start with a pure "module-only" parser
  while (vt_esl_pos++ < vt_esl_end) {
    ch = *vt_esl_pos;

    if (ch == 32 || ch < 14 && ch > 8) {
      continue;
    }

    switch (ch) {
      case 'e':
        if (vt_esl_openTokenDepth == 0 && vt_esl_keywordStart(vt_esl_pos) && memcmp(vt_esl_pos + 1, vt_esl_XPORT, 5 * 2) == 0) {
          if (vt_esl_tryParseExportStatement()) {
            vt_esl_lastTokenPos = (vt_esl_char16_t*)vt_esl_STATEMENT_END;
            continue;
          }
          // export might have been a non-pure declaration
          if (!vt_esl_facade) {
            vt_esl_lastTokenPos = vt_esl_pos;
            goto mainparse;
          }
        }
        break;
      case 'i':
        if (*(vt_esl_pos + 1) == 'm' && vt_esl_keywordStart(vt_esl_pos) && memcmp(vt_esl_pos + 2, vt_esl_PORT, 4 * 2) == 0) {
          vt_esl_tryParseImportStatement();
          break;
        }
        // A bare `interface` is a non-import statement: leave the facade fast
        // path like any other token so the main parser skips its body (where a
        // member type must not be lexed as a runtime edge).
        if (vt_esl_keywordStart(vt_esl_pos) && vt_esl_isTsInterfaceKeyword(vt_esl_pos)) {
          vt_esl_facade = false;
          vt_esl_pos--;
          goto mainparse;
        }
        break;
      case ';':
        break;
      case '/': {
        vt_esl_char16_t next_ch = *(vt_esl_pos + 1);
        if (next_ch == '/') {
          vt_esl_lineComment();
          // dont update lastToken
          continue;
        }
        else if (next_ch == '*') {
          vt_esl_blockComment(true);
          // dont update lastToken
          continue;
        }
        // fallthrough
      }
      default:
        // as soon as we hit a non-module token, we go to main parser
        vt_esl_facade = false;
        vt_esl_pos--;
        goto mainparse; // oh yeahhh
    }
    vt_esl_lastTokenPos = vt_esl_pos;
  }

  if (vt_esl_has_error)
    return false;

  // the minimal build has no facade fast-path; everything goes through mainparse
  mainparse:
  while (vt_esl_pos++ < vt_esl_end) {
    ch = *vt_esl_pos;

    if (ch == 32 || ch < 14 && ch > 8) {
      if (vt_esl_isBr(ch) && vt_esl_tsExportBindingDepth != 0) {
        vt_esl_resolveTsExportBindingLineBreak(vt_esl_pos);
        if (vt_esl_tsExportBindingDepth == 0)
          tsTypeAngleCandidate = NULL;
      }
      continue;
    }

    if (!vt_esl_consumeToken(ch, false, &tsTypeAngleCandidate))
      return false;
  }

  if (vt_esl_openTokenDepth || vt_esl_has_error || vt_esl_dynamicImportStackDepth)
    return false;

  if (vt_esl_pending_export_count != 0) {
    vt_esl_resolvePendingExports();
    // The resolver arena can still run out in the asm.js build.
    if (vt_esl_has_error)
      return false;
  }

  // succeess
  return true;
}
static void vt_esl_tryParseImportStatement () {
  vt_esl_char16_t* startPos = vt_esl_pos;

  vt_esl_pos += 6;

  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);

  // `import type ...` is type-only unless `type` is really the binding: a value
  // default import named `type` (`import type,`, `import type =`, and
  // `import type from 'x'` where `from` is the keyword) keeps a runtime edge.
  // Only `import type from from 'x'` (default binding named `from`) is type-only.
  bool typeOnly = false;
  if (ch == 't' && vt_esl_isTsTypeKeyword(vt_esl_pos)) {
    vt_esl_char16_t* savePos = vt_esl_pos;
    vt_esl_pos += 4;
    vt_esl_char16_t nextCh = vt_esl_commentWhitespace(true);
    bool typeIsBinding = nextCh == ',' || nextCh == '=';
    // `import type from ...`: `from` is the keyword and `type` the default
    // binding only when a string follows; `import type from from 'x'` binds
    // `from` and stays type-only.
    if (!typeIsBinding && nextCh == 'f' && memcmp(vt_esl_pos + 1, vt_esl_ROM, 3 * 2) == 0 &&
        (vt_esl_isBrOrWs(*(vt_esl_pos + 4)) || vt_esl_isQuote(*(vt_esl_pos + 4)) || *(vt_esl_pos + 4) == '/')) {
      vt_esl_char16_t* fromPos = vt_esl_pos;
      vt_esl_pos += 4;
      typeIsBinding = vt_esl_isQuote(vt_esl_commentWhitespace(true));
      vt_esl_pos = fromPos;
    }
    if (!typeIsBinding) {
      typeOnly = true;
      ch = nextCh;
    } else {
      vt_esl_pos = savePos;
    }
  }

  vt_esl_char16_t* maybePhasePos = vt_esl_pos;

  int phase_keyword = 0;

  if (ch == '.') {
    // import.meta
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
    // import.meta indicated by d == -2
    if (ch == 'm' && memcmp(vt_esl_pos + 1, vt_esl_ETA, 3 * 2) == 0 && (vt_esl_isSpread(vt_esl_lastTokenPos) || *vt_esl_lastTokenPos != '.')) {
      vt_esl_addImport(startPos, startPos, vt_esl_pos + 4, vt_esl_IMPORT_META);
      return;
    }
    else if (ch == 's' && memcmp(vt_esl_pos + 1, vt_esl_OURCE, 5 * 2) == 0 && (vt_esl_isSpread(vt_esl_lastTokenPos) || *vt_esl_lastTokenPos != '.')) {
      phase_keyword = 1;
      vt_esl_pos += 6;
      ch = vt_esl_commentWhitespace(true);
    }
    else if (ch == 'd' && memcmp(vt_esl_pos + 1, vt_esl_EFER, 4 * 2) == 0 && (vt_esl_isSpread(vt_esl_lastTokenPos) || *vt_esl_lastTokenPos != '.')) {
      phase_keyword = 2;
      vt_esl_pos += 5;
      ch = vt_esl_commentWhitespace(true);
    }
    else {
      return;
    }
  }
  else if (vt_esl_pos > startPos + 6 && ch == 's' && memcmp(vt_esl_pos + 1, vt_esl_OURCE, 5 * 2) == 0) {
    phase_keyword = 1;
    vt_esl_pos += 6;
    ch = vt_esl_commentWhitespace(true);
    // need a space or comment after the source keyword, and must not be followed by from keyword
    if (
      vt_esl_pos == maybePhasePos + 6 ||
      ch == ',' ||
      ch == 'f' && memcmp(vt_esl_pos + 1, &vt_esl_ROM[0], 3 * 2) == 0 && vt_esl_isBrOrWsOrPunctuatorNotDot(*(vt_esl_pos + 4))
    ) {
      vt_esl_pos = maybePhasePos;
      ch = *vt_esl_pos;
      phase_keyword = 0;
    }
  }
  else if (vt_esl_pos > startPos + 5 && ch == 'd' && memcmp(vt_esl_pos + 1, vt_esl_EFER, 4 * 2) == 0) {
    phase_keyword = 2;
    vt_esl_pos += 5;
    ch = vt_esl_commentWhitespace(true);
    // need a * after the defer keyword
    if (ch != '*') {
      vt_esl_pos = maybePhasePos;
      ch = *vt_esl_pos;
      phase_keyword = 0;
    }
  }

  // dynamic import
  if (ch == '(') {
    if (!vt_esl_pushOpenToken(vt_esl_ImportParen, vt_esl_pos))
      return;
    if (*vt_esl_lastTokenPos == '.')
      return;
    if (vt_esl_dynamicImportStackDepth == vt_esl_DYNAMIC_IMPORT_STACK_SIZE) {
      vt_esl_syntaxError();
      return;
    }
    // dynamic import indicated by positive d
    vt_esl_char16_t* dynamicPos = vt_esl_pos;
    // try parse a string, to record a safe dynamic import string
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
    vt_esl_addImport(startPos, vt_esl_pos, 0, dynamicPos);
    // `await` cannot precede a type, vetoing the member peek; `typeof
    // import('m')` is a namespace type in TS and dead code on a promise in JS.
    vt_esl_import_write_head->type_value_certain = *vt_esl_lastTokenPos == 't' && vt_esl_readPrecedingKeywordn(vt_esl_lastTokenPos - 1, vt_esl_AWAI, 4);
    if (*vt_esl_lastTokenPos == 'f' && vt_esl_readPrecedingKeywordn(vt_esl_lastTokenPos, vt_esl_TYPEOF, 6))
      vt_esl_import_write_head->type_only = true;
    if (phase_keyword > 0)
      vt_esl_import_write_head->import_ty = phase_keyword == 1 ? vt_esl_DynamicSourcePhase : vt_esl_DynamicDeferPhase;
    vt_esl_dynamicImportStack[vt_esl_dynamicImportStackDepth++] = vt_esl_import_write_head;
    if (ch == '\'') {
      vt_esl_stringLiteral(ch);
    }
    else if (ch == '"') {
      vt_esl_stringLiteral(ch);
    }
    else if (ch == '`' && vt_esl_noSubstitutionTemplate()) {
      // A no-substitution template literal is a constant string, so it is a
      // safe specifier exactly like a quoted one. An interpolated template
      // leaves noSubstitutionTemplate() false and falls through to the open-
      // token machinery, which records the import as unsafe (n stays unset).
      if (vt_esl_template_raw_cr)
        vt_esl_import_write_head->string_flags |= vt_esl_TemplateRawCR;
    }
    else {
      vt_esl_pos--;
      return;
    }
    vt_esl_pos++;
    vt_esl_char16_t* endPos = vt_esl_pos;
    ch = vt_esl_commentWhitespace(true);
    if (ch == ',') {
      vt_esl_pos++;
      ch = vt_esl_commentWhitespace(true);
      vt_esl_import_write_head->vt_esl_end = endPos;
      vt_esl_import_write_head->attr_index = vt_esl_pos;
      vt_esl_import_write_head->string_flags |= vt_esl_SafeString;
      vt_esl_pos--;
    }
    else if (ch == ')') {
      vt_esl_openTokenDepth--;
      vt_esl_import_write_head->vt_esl_end = endPos;
      vt_esl_import_write_head->statement_end = vt_esl_pos + 1;
      vt_esl_import_write_head->string_flags |= vt_esl_SafeString;
      vt_esl_classifyDynamicImportMember(vt_esl_import_write_head);
      vt_esl_dynamicImportStackDepth--;
    }
    else {
      vt_esl_pos--;
    }
    return;
  }

  if (ch == '{' && phase_keyword == 0) {
    // import statement only permitted at base-level
    if (vt_esl_openTokenDepth != 0) {
      vt_esl_pos--;
      return;
    }

    vt_esl_pos++;
    ch = vt_esl_readImportClause(vt_esl_import_count, false);
    if (ch != '}')
      return vt_esl_syntaxError();
    vt_esl_pos++;

    ch = vt_esl_commentWhitespace(true);
    if (ch == 'f' && memcmp(vt_esl_pos + 1, vt_esl_ROM, 3 * 2) != 0) {
      vt_esl_syntaxError();
      return;
    }

    vt_esl_pos += 4;
    ch = vt_esl_commentWhitespace(true);

    if (!vt_esl_isQuote(ch)) {
      return vt_esl_syntaxError();
    }

    vt_esl_readImportString(startPos, ch, false);
    if (typeOnly && vt_esl_import_write_head)
      vt_esl_import_write_head->type_only = true;
  }
  else {
    if (!(ch == '"' || ch == '\'' || ch == '*')) {
      // no space after "import" -> not an import keyword
      if (vt_esl_pos == startPos + 6) {
        vt_esl_pos--;
        return;
      }
    }
    // import defer * as foo mandates *;
    // import statement only permitted at base-level
    if (phase_keyword == 2 && ch != '*' || vt_esl_openTokenDepth != 0) {
      vt_esl_pos--;
      return;
    }
    // TS import-equals: `import A = require('m')` keeps a runtime CJS edge
    // (type-only under an `import type` modifier); a namespace alias RHS
    // (`import A = N.M`) is erased.
    if (phase_keyword == 0 && vt_esl_isTsIdentifierStart(ch)) {
      vt_esl_char16_t* clausePos = vt_esl_pos;
      vt_esl_readImportName(ch);
      if (vt_esl_pos != clausePos) {
        vt_esl_char16_t eqCh = vt_esl_commentWhitespace(true);
        if (eqCh == '=' && *(vt_esl_pos + 1) != '=') {
          vt_esl_pos++;
          vt_esl_char16_t rhCh = vt_esl_commentWhitespace(true);
          if (rhCh == 'r' && memcmp(vt_esl_pos + 1, vt_esl_EQUIRE, 6 * 2) == 0 && !vt_esl_isIdentifierCodeUnit(*(vt_esl_pos + 7))) {
            vt_esl_char16_t* requirePos = vt_esl_pos;
            vt_esl_pos += 7;
            if (vt_esl_commentWhitespace(true) == '(') {
              vt_esl_pos++;
              vt_esl_char16_t quote = vt_esl_commentWhitespace(true);
              if (vt_esl_isQuote(quote)) {
                vt_esl_readImportString(startPos, quote, false);
                if (vt_esl_has_error)
                  return;
                if (typeOnly && vt_esl_import_write_head)
                  vt_esl_import_write_head->type_only = true;
                vt_esl_pos++;
                if (vt_esl_commentWhitespace(true) != ')')
                  vt_esl_pos--;
                return;
              }
            }
            vt_esl_pos = requirePos;
          }
          vt_esl_skipTsErasedTail(true, false);
          vt_esl_pos--;
          return;
        }
        vt_esl_pos = clausePos;
        ch = *vt_esl_pos;
      }
    }
    if (!vt_esl_isQuote(ch))
      vt_esl_collectStaticImportBindings(ch, phase_keyword, vt_esl_import_count, false);
    while (vt_esl_pos < vt_esl_end) {
      ch = *vt_esl_pos;
      if (vt_esl_isQuote(ch)) {
        vt_esl_readImportString(startPos, ch, phase_keyword);
        if (typeOnly && vt_esl_import_write_head)
          vt_esl_import_write_head->type_only = true;
        return;
      }
      vt_esl_pos++;
    }
    vt_esl_syntaxError();
  }
}
// True for a char that can end a value. skipExpression uses this to tell

// division from a regex: a '/' right after a value is division. Non-ASCII is

// always an identifier char here (every JS operator is ASCII), so it counts as

// a value — otherwise `x = π / 2` would read the '/' as a regex.

static bool vt_esl_isValueChar (vt_esl_char16_t c) {
  return c >= '0' && c <= '9' || c >= 'A' && c <= 'Z' || c >= 'a' && c <= 'z' || c == '_' || c == '$' || c >= 128;
}
static inline __attribute__((always_inline)) bool vt_esl_isTsKeywordSeparator (vt_esl_char16_t ch) {
  return vt_esl_isBrOrWs(ch) || ch == '/';
}
// True for the contextual `type` token, not identifiers like `typeof`. The

// follower begins an import/export clause: whitespace (`type T`, `type from`),

// `{` (`type{`), `*` (`type* as ns`) or `/` (a `type/*c*/{ ... }` comment).

static inline __attribute__((always_inline)) bool vt_esl_isTsTypeKeyword (vt_esl_char16_t* vt_esl_pos) {
  if (*vt_esl_pos != 't' || memcmp(vt_esl_pos + 1, vt_esl_YPE, 3 * 2) != 0)
    return false;
  vt_esl_char16_t after = *(vt_esl_pos + 4);
  return vt_esl_isTsKeywordSeparator(after) || after == '{' || after == '*';
}
static inline __attribute__((always_inline)) bool vt_esl_isTsInterfaceKeyword (vt_esl_char16_t* vt_esl_pos) {
  return *vt_esl_pos == 'i' && memcmp(vt_esl_pos + 1, vt_esl_NTERFACE, 8 * 2) == 0 &&
    vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 9));
}
// An identifier may begin here. Type/interface names never start with a digit,

// and escaped declaration names are erased without entering the export list.

static inline __attribute__((always_inline)) bool vt_esl_isTsIdentifierStart (vt_esl_char16_t c) {
  return c != '\\' && !(c >= '0' && c <= '9') && vt_esl_isIdentifierCodeUnit(c);
}
// `type` is a modifier when another specifier name follows. A bare `type` or

// `type as T` names the value `type`; `type as as T` modifies the name `as`.

static inline __attribute__((always_inline)) bool vt_esl_tryTsTypeModifier (vt_esl_char16_t* ch) {
  if (!vt_esl_isTsTypeKeyword(vt_esl_pos))
    return false;
  vt_esl_char16_t* savePos = vt_esl_pos;
  vt_esl_pos += 4;
  vt_esl_char16_t afterCh = vt_esl_commentWhitespace(true);
  bool typeIsName = afterCh == ',' || afterCh == '}';
  if (!typeIsName && afterCh == 'a' && *(vt_esl_pos + 1) == 's' && vt_esl_isBrOrWsOrPunctuatorNotDot(*(vt_esl_pos + 2))) {
    vt_esl_char16_t* asPos = vt_esl_pos;
    vt_esl_pos += 2;
    vt_esl_char16_t afterAs = vt_esl_commentWhitespace(true);
    // A terminated `type as` is the type-only specifier `as`.
    typeIsName = afterAs != ',' && afterAs != '}';
    if (afterAs == 'a' && *(vt_esl_pos + 1) == 's' && vt_esl_isBrOrWsOrPunctuatorNotDot(*(vt_esl_pos + 2))) {
      // `type as as X` renames the type `as`; a terminated `type as as` is
      // still the value `type` renamed `as`.
      vt_esl_pos += 2;
      vt_esl_char16_t afterSecond = vt_esl_commentWhitespace(true);
      typeIsName = !vt_esl_isTsIdentifierStart(afterSecond) && afterSecond != '\\';
    }
    vt_esl_pos = asPos;
  }
  if (typeIsName) {
    vt_esl_pos = savePos;
    return false;
  }
  *ch = afterCh;
  return true;
}
static inline __attribute__((always_inline)) bool vt_esl_isTsTypeOnlySpecifier (bool typeOnlyStatement, vt_esl_char16_t* ch) {
  return typeOnlyStatement || (*ch == 't' && vt_esl_tryTsTypeModifier(ch));
}
// Consumes a comment, string, or template literal so no bracket, angle, or

// `import` inside one is misread while skipping erased type syntax. pos AT the

// candidate char; returns true and leaves pos AT the last consumed char when it

// was one, false with pos unchanged otherwise. Templates are skipped whole,

// including `${ ... }` substitutions, via skipTsBalanced on the inner brace.

// All starters lie in '"'..'`', so callers can reject ordinary type text first.

static bool vt_esl_skipTsTrivia (vt_esl_char16_t ch, bool stopAtLineBreak) {
  if (ch == '/') {
    vt_esl_char16_t next = *(vt_esl_pos + 1);
    if (next == '/') {
      vt_esl_lineComment();
      return true;
    }
    if (next == '*') {
      vt_esl_blockComment(!stopAtLineBreak);
      return true;
    }
    return false;
  }
  if (vt_esl_isQuote(ch)) {
    vt_esl_stringLiteral(ch);
    return true;
  }
  if (ch == '`') {
    while (++vt_esl_pos <= vt_esl_end) {
      vt_esl_char16_t c = *vt_esl_pos;
      if (c == '`')
        return true;
      if (c == '\\') {
        vt_esl_pos++;
      } else if (c == '$' && *(vt_esl_pos + 1) == '{') {
        vt_esl_pos++;
        // skipTsBalanced leaves pos AT the char after the matching '}'; step
        // back so the loop's ++pos re-reads it. Otherwise a substitution at the
        // very end (`\`${T}\``) skips the closing backtick and the scan runs
        // past the template into the following code.
        vt_esl_skipTsBalanced();
        vt_esl_pos--;
      }
    }
    return true;
  }
  return false;
}
// A line-leading token that can only continue a type keeps the erased region

// open across the break: union/intersection arms, conditional-type branches

// (`? X : Y`), a `extends` constraint, an arrow result or a qualified-name

// segment. None of these can begin a JS statement, so ASI never applies there.

static bool vt_esl_tryTsTypeContinuation (bool commaTerminates) {
  vt_esl_char16_t* savePos = vt_esl_pos;
  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
  if (commaTerminates && ch == ',')
    return true;
  if (ch == '|' || ch == '&' || ch == '?' || ch == ':' || ch == '.') {
    vt_esl_pos++;
    return true;
  }
  if (ch == '=' && *(vt_esl_pos + 1) == '>') {
    vt_esl_pos += 2;
    return true;
  }
  if (ch == 'e' && memcmp(vt_esl_pos + 1, vt_esl_XTENDS, 6 * 2) == 0 && vt_esl_isBrOrWsOrPunctuatorNotDot(*(vt_esl_pos + 7))) {
    vt_esl_pos += 7;
    return true;
  }
  vt_esl_pos = savePos;
  return false;
}
// pos AT an opener: '<' (type parameter / argument list) or '(' / '[' / '{'.

// Skips the balanced region opaquely, leaving pos AT the char after the

// matching closer. Comments, strings, and templates are consumed so a bracket

// inside one is ignored; nested openers recurse. For angles, `>>` / `>>>` close

// multiple levels and `=>` never closes. Nothing here re-enters the tokenizer,

// so an `import(...)` inside erased type text records no runtime edge. Returns

// false at EOF when the region is unbalanced.

static bool vt_esl_skipTsBalanced () {
  vt_esl_char16_t open = *vt_esl_pos;
  if (open == '<') {
    int angle = 0;
    while (vt_esl_pos <= vt_esl_end) {
      vt_esl_char16_t ch = *vt_esl_pos;
      if (ch == '<') {
        angle++;
      } else if (ch == '>') {
        // `=>` is not a closer.
        if (*(vt_esl_pos - 1) != '=' && --angle == 0) {
          vt_esl_pos++;
          return true;
        }
      } else if (ch == '(' || ch == '[' || ch == '{') {
        if (!vt_esl_skipTsBalanced())
          return false;
        continue;
      } else if (ch >= '"' && ch <= '`' && vt_esl_skipTsTrivia(ch, false)) {
        // pos left AT the last consumed char; fall through to the pos++ below.
      }
      vt_esl_pos++;
    }
    return false;
  }
  vt_esl_char16_t close = open == '(' ? ')' : open == '[' ? ']' : '}';
  while (++vt_esl_pos <= vt_esl_end) {
    vt_esl_char16_t ch = *vt_esl_pos;
    if (ch == close) {
      vt_esl_pos++;
      return true;
    }
    if (ch == '(' || ch == '[' || ch == '{') {
      if (!vt_esl_skipTsBalanced())
        return false;
      vt_esl_pos--;
    } else if (ch >= '"' && ch <= '`') {
      vt_esl_skipTsTrivia(ch, false);
    }
  }
  return false;
}
// Scans declaration heritage or a module name through its body and skips the

// body opaquely. Entry: pos AT ch. Exit: pos AT the char after the body.

static void vt_esl_skipTsDeclarationBody (vt_esl_char16_t ch) {
  // `module 'name'` has no body unless a `{` follows.
  if (vt_esl_isQuote(ch)) {
    vt_esl_stringLiteral(ch);
    vt_esl_pos++;
    if (vt_esl_commentWhitespace(true) == '{')
      vt_esl_skipTsBalanced();
    return;
  }
  while (vt_esl_pos < vt_esl_end && ch != '{' && ch != ';') {
    if (ch == '<' || ch == '(' || ch == '[') {
      if (!vt_esl_skipTsBalanced())
        return;
    } else {
      if (ch == '/' || vt_esl_isQuote(ch) || ch == '`')
        vt_esl_skipTsTrivia(ch, false);
      vt_esl_pos++;
    }
    ch = vt_esl_commentWhitespace(true);
  }
  if (ch == '{')
    vt_esl_skipTsBalanced();
}
// pos AT a `type` or `interface` keyword candidate that begins a declaration.

// Consumes the whole declaration (alias RHS or interface body) so its erased

// contents never reach the tokenizer. On the `export` path (bare == false) the

// declared name is recorded as a type-only export; a bare declaration

// (bare == true, `type Foo = ...` / `interface Foo {}` with no `export`)

// produces no export, it only shields its body's `import(...)` types from

// becoming runtime edges. Returns false without moving pos when this is not a

// declaration, so the caller falls back to its normal paths.

//

// The two modes differ only in the entry ambiguity: after `export`, `type` /

// `interface` are unambiguously the declaration keyword, so invalid input with

// a name on the next line is handled best-effort. At statement position without

// `export`, `type` is also a valid identifier, so a bare alias is only accepted

// as `type <name> =` on the same line (`type\nX` is `type` then, via ASI, `X`;

// `type as T`, `type()` are value expressions). `interface Foo {` has no value

// meaning, so it needs no `=` confirmation.

static bool vt_esl_tryTsTypeDeclaration (bool bare) {
  vt_esl_char16_t* savePos = vt_esl_pos;
  bool isInterface = *vt_esl_pos == 'i';
  int keywordLen;
  if (isInterface) {
    if (!vt_esl_isTsInterfaceKeyword(vt_esl_pos))
      return false;
    keywordLen = 9;
  }
  else {
    if (!vt_esl_isTsTypeKeyword(vt_esl_pos))
      return false;
    keywordLen = 4;
  }
  vt_esl_pos += keywordLen;

  // The export path handles a name on the next line best-effort. A bare
  // declaration must stop at the break so a value `type` on its own line is
  // not swallowed.
  vt_esl_char16_t nameCh = vt_esl_commentWhitespace(!bare);
  bool reportExport = vt_esl_isTsIdentifierStart(nameCh);
  if (!reportExport && nameCh != '\\') {
    vt_esl_pos = savePos;
    return false;
  }

  vt_esl_char16_t* nameStart = vt_esl_pos;
  vt_esl_readToWsOrPunctuator(nameCh);
  vt_esl_char16_t* nameEnd = vt_esl_pos;

  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
  if (ch == '<') {
    if (!vt_esl_skipTsBalanced()) {
      vt_esl_syntaxError();
      return true;
    }
    ch = vt_esl_commentWhitespace(true);
  }

  // A bare alias is only a declaration when a `=` follows the (optional) type
  // parameters. Without it (`type foo` used as a value, `type as X`) restore
  // and let the normal tokenizer handle it. `interface`'s `{` body is
  // unambiguous, so no confirmation is needed there.
  if (bare && !isInterface && ch != '=') {
    vt_esl_pos = savePos;
    return false;
  }

  if (!bare && reportExport) {
    vt_esl_addExport(nameStart, nameEnd, nameStart, nameEnd);
    vt_esl_export_write_head->import_name_ty |= vt_esl_TYPE_ONLY_EXPORT;
  }

  if (isInterface) {
    // Scan the `extends` / `implements` heritage to the body `{`, skipping any
    // type-argument list (`extends Bar<{ x }>`) balanced so an inner brace is
    // not mistaken for the body, then skip the body itself balanced. The whole
    // declaration is erased, so no member (`load(): import('m')`) must reach the
    // tokenizer and record a bogus edge.
    vt_esl_skipTsDeclarationBody(ch);
  }
  else {
    // `type Foo = <rhs>`: skip to '=', then skip the erased RHS
    // (skipTsErasedTail), pending an operand so a line break directly after the
    // '=' keeps the type open.
    while (vt_esl_pos < vt_esl_end && ch != '=' && ch != ';' && !vt_esl_isBr(ch))
      ch = (vt_esl_pos++, vt_esl_commentWhitespace(false));
    if (ch == '=') {
      vt_esl_pos++;
      vt_esl_skipTsErasedTail(true, false);
    }
  }
  vt_esl_pos--;
  return true;
}
// Erased-region scan to the statement end: a depth-0 ';', EOF, or an ASI line

// break once the current operand is complete. `operandPending` is true after

// any operator or prefix keyword (`keyof`, `|`, `=>`, ...) that still needs an

// operand, so a line break there keeps the region open (`type T = keyof\n

// Foo`); it is false after a value (name, string, template, balanced region),

// where a line break ends the region by ASI unless a type-only continuation

// token follows (tryTsTypeContinuation). With commaTerminates, a depth-0 comma

// is also a terminator. Leaves pos AT the terminator.

static void vt_esl_skipTsErasedTail (bool operandPending, bool commaTerminates) {
  while (vt_esl_pos <= vt_esl_end) {
    vt_esl_char16_t ch = *vt_esl_pos;
    if (ch == ';' || commaTerminates && ch == ',')
      break;
    if (vt_esl_isBr(ch)) {
      if (!operandPending) {
        if (!vt_esl_tryTsTypeContinuation(commaTerminates))
          break;
        operandPending = true;
      }
      else {
        vt_esl_pos++;
      }
      continue;
    }
    if (vt_esl_isWsNotBr(ch)) {
      vt_esl_pos++;
      continue;
    }
    if (ch == '}' && vt_esl_openTokenDepth > 0)
      break;
    if (ch == '<' || ch == '(' || ch == '[' || ch == '{') {
      if (!vt_esl_skipTsBalanced())
        break;
      operandPending = false;
      continue;
    }
    bool multilineComment = ch == '/' && *(vt_esl_pos + 1) == '*';
    if (ch >= '"' && ch <= '`' && vt_esl_skipTsTrivia(ch, true)) {
      bool sawLineBreak = ch == '/' && vt_esl_isBr(*vt_esl_pos);
      if (sawLineBreak && multilineComment) {
        // blockComment starts scanning after its opening position.
        vt_esl_pos--;
        vt_esl_blockComment(true);
      }
      // A comment leaves operandPending unchanged (it is not a token); a
      // string / template is a value, so the operand is now satisfied.
      if (ch != '/')
        operandPending = false;
      vt_esl_pos++;
      if (sawLineBreak && !operandPending) {
        if (!vt_esl_tryTsTypeContinuation(commaTerminates))
          break;
        operandPending = true;
      }
      continue;
    }
    if (vt_esl_isTsIdentifierStart(ch) || ch >= '0' && ch <= '9') {
      // A prefix type keyword (`keyof Foo`, `typeof x`, `new () => T`, ...)
      // still needs an operand, so a following line break must not end the
      // alias; any other identifier completes the current operand.
      vt_esl_char16_t* wordStart = vt_esl_pos;
      vt_esl_readToWsOrPunctuator(ch);
      operandPending = vt_esl_isTsTypePrefixKeyword(wordStart, vt_esl_pos);
      continue;
    }
    // An operator (`|`, `&`, `.`, `?`, `:`, `,`, `=>`, ...) needs an
    // operand next; `)`, `]`, `}` already advanced via skipTsBalanced.
    operandPending = true;
    vt_esl_pos++;
  }
}
// True for a leading type operator keyword that must bind an operand to its

// right (`keyof T`, `typeof x`, `readonly T[]`, `unique symbol`, `infer U`,

// `new () => T`, `abstract new () => T`, `import('m')`). A line break after one

// continues the type, so the erased alias RHS must not end there. Matched on

// exact length + memcmp so `newish` / `imports` (longer words) do not qualify.

static bool vt_esl_isTsTypePrefixKeyword (vt_esl_char16_t* start, vt_esl_char16_t* afterEnd) {
  switch (afterEnd - start) {
    case 3: return memcmp(start, vt_esl_NEW, 3 * 2) == 0;
    case 5: return memcmp(start, vt_esl_KEYOF, 5 * 2) == 0 || memcmp(start, vt_esl_INFER, 5 * 2) == 0;
    case 6: return memcmp(start, vt_esl_TYPEOF, 6 * 2) == 0 || memcmp(start, vt_esl_UNIQUE, 6 * 2) == 0 ||
                   memcmp(start, vt_esl_IMPORT, 6 * 2) == 0;
    case 8: return memcmp(start, vt_esl_READONLY, 8 * 2) == 0 || memcmp(start, vt_esl_ABSTRACT, 8 * 2) == 0;
    default: return false;
  }
}
// `export enum E` / `export namespace N`: records the declared runtime value

// name; the (non-erasable) body tokenizes as JS. Leaves pos before the char

// after the name, matching the class declaration convention.

static bool vt_esl_tryTsValueDeclarationName (vt_esl_char16_t ch) {
  int keywordLen;
  if (ch == 'e' && memcmp(vt_esl_pos + 1, vt_esl_NUM, 3 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 4)))
    keywordLen = 4;
  else if (ch == 'n' && memcmp(vt_esl_pos + 1, vt_esl_AMESPACE, 8 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 9)))
    keywordLen = 9;
  else
    return false;
  vt_esl_char16_t* savePos = vt_esl_pos;
  vt_esl_pos += keywordLen;
  ch = vt_esl_commentWhitespace(true);
  if (!vt_esl_isTsIdentifierStart(ch)) {
    vt_esl_pos = savePos;
    return false;
  }
  vt_esl_char16_t* nameStart = vt_esl_pos;
  vt_esl_readToWsOrPunctuator(ch);
  vt_esl_addExport(nameStart, vt_esl_pos, nameStart, vt_esl_pos);
  vt_esl_pos--;
  return true;
}
// `export declare <declaration>`: the declaration is ambient and fully erased,

// but its name stays importable, so it is recorded as a type-only export.

// Modifier and declaration-kind keywords are skipped to the declared name; a

// non-identifier there (`declare module 'm'`) records nothing.

static void vt_esl_tsAmbientBindingList (vt_esl_char16_t ch) {
  while (vt_esl_pos <= vt_esl_end) {
    vt_esl_Export* previousExport = vt_esl_export_write_head;
    vt_esl_char16_t* bindingStart = vt_esl_pos;
    ch = vt_esl_readBindingTarget(ch);
    if (vt_esl_pos == bindingStart)
      return;
    for (vt_esl_Export* exprt = previousExport == NULL ? vt_esl_first_export : previousExport->next;
        exprt != NULL; exprt = exprt->next)
      exprt->import_name_ty |= vt_esl_TYPE_ONLY_EXPORT;
    if (ch == ':' || ch == '=') {
      vt_esl_pos++;
      vt_esl_skipTsErasedTail(true, true);
      ch = *vt_esl_pos;
    }
    if (ch != ',')
      return;
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
  }
}
static void vt_esl_tsAmbientExportDeclaration () {
  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
  if (vt_esl_tryTsTypeDeclaration(false))
    return;
  bool bindingList = false;
  bool functionDeclaration = false;
  bool bodyDeclaration = false;
  for (bool matched = true; matched;) {
    matched = false;
    if ((ch == 'e' || ch == 'n') && vt_esl_tryTsValueDeclarationName(ch)) {
      vt_esl_export_write_head->import_name_ty |= vt_esl_TYPE_ONLY_EXPORT;
      vt_esl_pos++;
      vt_esl_skipTsDeclarationBody(*vt_esl_pos);
      vt_esl_pos--;
      return;
    }
    switch (ch) {
      case 'a':
        if (memcmp(vt_esl_pos, vt_esl_ABSTRACT, 8 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 8))) {
          vt_esl_pos += 8;
          matched = true;
        }
        break;
      case 'c':
        if (memcmp(vt_esl_pos + 1, vt_esl_LASS, 4 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 5))) {
          vt_esl_pos += 5;
          bodyDeclaration = true;
          bindingList = false;
          matched = true;
        }
        else if (memcmp(vt_esl_pos + 1, vt_esl_ONST, 4 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 5))) {
          vt_esl_pos += 5;
          bindingList = true;
          matched = true;
        }
        break;
      case 'l':
        if (*(vt_esl_pos + 1) == 'e' && *(vt_esl_pos + 2) == 't' && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 3))) {
          vt_esl_pos += 3;
          bindingList = true;
          matched = true;
        }
        break;
      case 'v':
        if (*(vt_esl_pos + 1) == 'a' && *(vt_esl_pos + 2) == 'r' && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 3))) {
          vt_esl_pos += 3;
          bindingList = true;
          matched = true;
        }
        break;
      case 'f':
        if (memcmp(vt_esl_pos + 1, vt_esl_UNCTION, 7 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 8))) {
          vt_esl_pos += 8;
          functionDeclaration = true;
          matched = true;
        }
        break;
      case 'm':
        if (memcmp(vt_esl_pos + 1, vt_esl_ODULE, 5 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 6))) {
          vt_esl_pos += 6;
          bodyDeclaration = true;
          matched = true;
        }
        break;
    }
    if (matched)
      ch = vt_esl_commentWhitespace(true);
  }
  if (bindingList) {
    vt_esl_tsAmbientBindingList(ch);
    vt_esl_pos--;
    return;
  }
  if (vt_esl_isTsIdentifierStart(ch)) {
    vt_esl_char16_t* nameStart = vt_esl_pos;
    vt_esl_readToWsOrPunctuator(ch);
    vt_esl_addExport(nameStart, vt_esl_pos, nameStart, vt_esl_pos);
    vt_esl_export_write_head->import_name_ty |= vt_esl_TYPE_ONLY_EXPORT;
    ch = *vt_esl_pos;
  }
  if (bodyDeclaration)
    vt_esl_skipTsDeclarationBody(ch);
  else
    vt_esl_skipTsErasedTail(functionDeclaration, false);
  vt_esl_pos--;
}
// pos AT the keyword following `declare`. The separator check keeps a class

// field named after a keyword (`declare type: T`) a field.

static bool vt_esl_isTsAmbientDeclarationKeyword (vt_esl_char16_t ch) {
  switch (ch) {
    case 'a': return memcmp(vt_esl_pos, vt_esl_ABSTRACT, 8 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 8));
    case 'c': return (memcmp(vt_esl_pos + 1, vt_esl_LASS, 4 * 2) == 0 || memcmp(vt_esl_pos + 1, vt_esl_ONST, 4 * 2) == 0) && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 5));
    case 'e': return memcmp(vt_esl_pos + 1, vt_esl_NUM, 3 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 4));
    case 'f': return memcmp(vt_esl_pos + 1, vt_esl_UNCTION, 7 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 8));
    case 'g': return memcmp(vt_esl_pos + 1, vt_esl_LOBAL, 5 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 6));
    case 'i': return vt_esl_isTsInterfaceKeyword(vt_esl_pos);
    case 'l': return *(vt_esl_pos + 1) == 'e' && *(vt_esl_pos + 2) == 't' && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 3));
    case 'm': return memcmp(vt_esl_pos + 1, vt_esl_ODULE, 5 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 6));
    case 'n': return memcmp(vt_esl_pos + 1, vt_esl_AMESPACE, 8 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 9));
    case 't': return vt_esl_isTsTypeKeyword(vt_esl_pos);
    case 'v': return *(vt_esl_pos + 1) == 'a' && *(vt_esl_pos + 2) == 'r' && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 3));
    default: return false;
  }
}
// pos AT a `declare` candidate at statement position. `declare` is also a

// plain identifier, so it only counts when a declaration keyword follows on the

// same line. The ambient declaration is erased whole and records nothing; only

// `export declare` (tsAmbientExportDeclaration) reports names.

static bool vt_esl_tryTsAmbientDeclaration () {
  if (memcmp(vt_esl_pos + 1, vt_esl_ECLARE, 6 * 2) != 0 || !vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 7)))
    return false;
  vt_esl_char16_t* savePos = vt_esl_pos;
  vt_esl_pos += 7;
  vt_esl_char16_t ch = vt_esl_commentWhitespace(false);
  if (!vt_esl_isTsAmbientDeclarationKeyword(ch)) {
    vt_esl_pos = savePos;
    return false;
  }
  if ((ch == 't' || ch == 'i') && vt_esl_tryTsTypeDeclaration(true))
    return true;
  // A binding list or function signature runs to the statement end, with the
  // keyword (and function name) consumed first so a line break after them
  // cannot end the erased region. Body declarations end at their closing brace.
  if (ch == 'l' || ch == 'v' || ch == 'f' || ch == 'c' && *(vt_esl_pos + 1) == 'o') {
    vt_esl_pos += ch == 'f' ? 8 : ch == 'c' ? 5 : 3;
    ch = vt_esl_commentWhitespace(true);
    if (ch == 'e' && memcmp(vt_esl_pos + 1, vt_esl_NUM, 3 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 4))) {
      vt_esl_skipTsDeclarationBody(ch);
    }
    else {
      bool named = vt_esl_isTsIdentifierStart(ch);
      if (named)
        vt_esl_readToWsOrPunctuator(ch);
      vt_esl_skipTsErasedTail(!named, false);
    }
  }
  else {
    if (ch == 'm') {
      vt_esl_pos += 6;
      ch = vt_esl_commentWhitespace(true);
    }
    vt_esl_skipTsDeclarationBody(ch);
  }
  vt_esl_pos--;
  return true;
}
// Skips an initializer or default-value expression, returning the depth-0

// terminator (',' or ';', or an enclosing ')'/']'/'}' that the expression did

// not open) and leaving pos AT it. With `asi` set, a line break following a

// value also terminates, so the statement after an automatic semicolon is never

// read as another binding. Entry: pos AT the char before the expression (the

// '=' of an initializer, or the '[' of a computed key). `bindingClose` is the

// enclosing destructuring closer, or zero outside a binding pattern.

static vt_esl_char16_t vt_esl_skipExpression (bool asi, vt_esl_char16_t bindingClose) {
  // Rides consumeToken (the single tokenizer) so the regex/keyword/import rules
  // match the main loop exactly. Ends at a ',' / ';' / enclosing closer at the
  // entry depth, or - with asi - a line break after a value. Entry: pos AT the
  // char before the expression (the '=' of an initializer or the '[' of a
  // computed key); that char is the previous token, so a leading '/' is a regex.
  uint32_t baseDepth = vt_esl_openTokenDepth;
  bool lastWasValue = false;
  vt_esl_char16_t* tsTypeAngleCandidate = NULL;
  vt_esl_lastTokenPos = vt_esl_pos;
  while (vt_esl_pos++ < vt_esl_end) {
    vt_esl_char16_t ch = *vt_esl_pos;
    if (vt_esl_isWsNotBr(ch))
      continue;
    if (vt_esl_openTokenDepth == baseDepth) {
      if (ch == ',') {
        if (tsTypeAngleCandidate != NULL) {
          vt_esl_resolveTsTypeAngleCandidate(tsTypeAngleCandidate);
          tsTypeAngleCandidate = NULL;
        }
        if (bindingClose == '\0' ||
            (vt_esl_tsTypeAngleEnd == NULL || vt_esl_pos >= vt_esl_tsTypeAngleEnd) && vt_esl_isTsBindingPatternSeparator(bindingClose))
          return ch;
      }
      if (ch == ';' || ch == ')' || ch == ']' || ch == '}')
        return ch;
      if (asi && lastWasValue && vt_esl_isBr(ch))
        return ch;
    }
    if (vt_esl_isBr(ch))
      continue;
    vt_esl_char16_t* before = vt_esl_lastTokenPos;
    vt_esl_consumeToken(ch, bindingClose != '\0', &tsTypeAngleCandidate);
    if (vt_esl_has_error)
      return '\0';
    if (vt_esl_lastTokenPos == before) {
      // a comment: a line comment can land on the ASI-terminating line break
      if (asi && vt_esl_openTokenDepth == baseDepth && lastWasValue && vt_esl_isBr(*vt_esl_pos))
        return *vt_esl_pos;
    }
    else {
      lastWasValue = vt_esl_isTokenValue(ch);
    }
  }
  return '\0';
}
// pos AT a binding target: an identifier or a nested '{'/'[' destructuring

// pattern. Adds the bound name(s), then skips trailing whitespace/comments and

// returns the next significant char with pos AT it. pos is left unchanged when

// no target is present (malformed input or the end of a binding list).

static vt_esl_char16_t vt_esl_readBindingTarget (vt_esl_char16_t ch) {
  if (ch == '{' || ch == '[') {
    vt_esl_readBindingPattern();
    vt_esl_pos++;
  } else {
    vt_esl_char16_t* nameStart = vt_esl_pos;
    vt_esl_readToWsOrPunctuator(ch);
    if (vt_esl_pos > nameStart)
      vt_esl_addExport(nameStart, vt_esl_pos, nameStart, vt_esl_pos);
  }
  return vt_esl_commentWhitespace(true);
}
// pos AT '{' or '['. Adds every identifier bound by the destructuring pattern,

// resolving aliases ({ a: b } adds b), defaults ({ a = 1 } adds a), rest

// (...rest adds rest) and arbitrary nesting. Leaves pos AT the matching closer.

static void vt_esl_readBindingPattern () {
  bool isObject = *vt_esl_pos == '{';
  vt_esl_char16_t close = isObject ? '}' : ']';
  vt_esl_pos++;
  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
  while (ch != close && vt_esl_pos <= vt_esl_end) {
    // ...rest element
    if (ch == '.' && *(vt_esl_pos + 1) == '.' && *(vt_esl_pos + 2) == '.') {
      vt_esl_pos += 3;
      ch = vt_esl_commentWhitespace(true);
      ch = vt_esl_readBindingTarget(ch);
      continue;
    }
    if (isObject) {
      vt_esl_char16_t* keyStart = vt_esl_pos;
      vt_esl_char16_t* keyEnd = vt_esl_pos;
      if (ch == '[') {
        vt_esl_skipExpression(false, close); // computed key: pos AT matching ']'
        vt_esl_pos++;
        ch = vt_esl_commentWhitespace(true);
      } else if (vt_esl_isQuote(ch)) {
        vt_esl_stringLiteral(ch);
        vt_esl_pos++;
        ch = vt_esl_commentWhitespace(true);
      } else if (ch >= '0' && ch <= '9') {
        ch = *(++vt_esl_pos);
        while ((ch >= '0' && ch <= '9') || ch == '.' || ch == '_' ||
               ch == 'e' || ch == 'E' || ch == 'n' ||
               ch == 'x' || ch == 'X' || ch == 'b' || ch == 'B' || ch == 'o' || ch == 'O' ||
               (ch >= 'a' && ch <= 'f') || (ch >= 'A' && ch <= 'F') ||
               ((ch == '+' || ch == '-') && (*(vt_esl_pos - 1) == 'e' || *(vt_esl_pos - 1) == 'E')))
          ch = *(++vt_esl_pos);
        ch = vt_esl_commentWhitespace(true);
      } else {
        vt_esl_readToWsOrPunctuator(ch);
        keyEnd = vt_esl_pos;
        ch = vt_esl_commentWhitespace(true);
      }
      // { key: target } binds target; shorthand { key } / { key = default }
      // binds the key. A computed ([expr]) or string key has no shorthand.
      if (ch == ':') {
        vt_esl_pos++;
        ch = vt_esl_commentWhitespace(true);
        ch = vt_esl_readBindingTarget(ch);
      } else if (keyEnd > keyStart) {
        vt_esl_addExport(keyStart, keyEnd, keyStart, keyEnd);
      }
    } else if (ch == ',') { // array elision
      vt_esl_pos++;
      ch = vt_esl_commentWhitespace(true);
      continue;
    } else {
      ch = vt_esl_readBindingTarget(ch);
    }
    if (ch == '=')
      ch = vt_esl_skipExpression(false, close); // default value
    if (ch == ',') {
      vt_esl_pos++;
      ch = vt_esl_commentWhitespace(true);
    } else {
      break;
    }
  }
}
// Re-enters the declaration owner only after the main tokenizer has proven a

// comma is outside the current annotation or initializer.

static void vt_esl_resumeTsExportBindingList () {
  vt_esl_tsExportBindingDepth = 0;
  while (vt_esl_pos++ < vt_esl_end) {
    vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
    vt_esl_char16_t* bindingStart = vt_esl_pos;
    ch = vt_esl_readBindingTarget(ch);
    if (vt_esl_pos == bindingStart)
      break;
    if (ch == ':') {
      vt_esl_tsExportBindingDepth = 1;
      return;
    }
    if (ch == '=') {
      vt_esl_tsExportInitializerStart = vt_esl_pos;
      vt_esl_tsExportBindingDepth = vt_esl_TS_EXPORT_BINDING_INITIALIZER;
      return;
    }
    if (ch != ',')
      break;
  }
  // the list ended on the first char of whatever follows it
  vt_esl_pos--;
}
// A contextual binding name is a type prefix only when the comma is inside a

// balanced angle list. `abstract` additionally needs a constructor signature.

static bool vt_esl_isTsTypeAnglePrefixContinuation (
    vt_esl_char16_t* start, vt_esl_char16_t* afterEnd, vt_esl_char16_t* operand, vt_esl_char16_t* comma) {
  if (start == NULL || !vt_esl_isTsTypePrefixKeyword(start, afterEnd))
    return false;
  vt_esl_char16_t* savePos = vt_esl_pos;
  bool previousHasError = vt_esl_has_error;
  uint32_t previousParseError = vt_esl_parse_error;
  bool continuation = true;
  if (*start == 'a') {
    vt_esl_pos = operand;
    continuation = memcmp(vt_esl_pos, vt_esl_NEW, 3 * 2) == 0 &&
      (vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 3)) || *(vt_esl_pos + 3) == '(' || *(vt_esl_pos + 3) == '<');
    if (continuation) {
      vt_esl_pos += 3;
      vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
      if (ch == '<' && vt_esl_skipTsBalanced())
        ch = vt_esl_commentWhitespace(true);
      continuation = ch == '(' && vt_esl_skipTsBalanced();
      if (continuation) {
        ch = vt_esl_commentWhitespace(true);
        continuation = ch == '=' && *(vt_esl_pos + 1) == '>';
      }
    }
  }
  if (continuation) {
    continuation = false;
    // Close the innermost list open at the comma. An earlier comparison's '<'
    // may pair with a later '>', but must not hide bindings after this list.
    vt_esl_char16_t* angleEnd = NULL;
    uint32_t angleDepth = 0;
    uint32_t commaDepth = 0;
    vt_esl_pos = vt_esl_tsExportInitializerStart;
    while (vt_esl_pos <= vt_esl_end) {
      if (vt_esl_pos >= comma && commaDepth == 0) {
        if (angleDepth == 0)
          break;
        commaDepth = angleDepth;
      }
      vt_esl_char16_t ch = *vt_esl_pos;
      if (ch == '<') {
        angleDepth++;
      } else if (ch == '>' && *(vt_esl_pos - 1) != '=' && angleDepth != 0) {
        if (--angleDepth < commaDepth) {
          angleEnd = vt_esl_pos + 1;
          break;
        }
      } else if (ch == '(' || ch == '[' || ch == '{') {
        if (!vt_esl_skipTsBalanced())
          break;
        continue;
      } else if (ch >= '"' && ch <= '`') {
        vt_esl_skipTsTrivia(ch, false);
      }
      vt_esl_pos++;
    }
    if (angleEnd != NULL) {
      angleEnd--;
      if (vt_esl_tsTypeAngleEnd == NULL || angleEnd > vt_esl_tsTypeAngleEnd)
        vt_esl_tsTypeAngleEnd = angleEnd;
      continuation = true;
    }
  }
  vt_esl_has_error = previousHasError;
  vt_esl_parse_error = previousParseError;
  vt_esl_pos = savePos;
  return continuation;
}
// pos AT a depth-0 ',' of an export binding initializer; a pure peek. The

// tokenizer cannot tell a type argument list from comparisons, so its commas

// (`new Map<K, V>()`, `x as Foo<A, B>`) surface here too. A binding separator

// is followed by declarators all the way to a `=`, `:` or the statement end,

// which no type argument list tail (`V>()`, `B, C>`) satisfies.

static bool vt_esl_isTsExportBindingSeparator (vt_esl_char16_t** tsTypeAngleCandidate) {
  if (*tsTypeAngleCandidate != NULL) {
    vt_esl_resolveTsTypeAngleCandidate(*tsTypeAngleCandidate);
    *tsTypeAngleCandidate = NULL;
  }
  if (vt_esl_tsTypeAngleEnd != NULL && vt_esl_pos < vt_esl_tsTypeAngleEnd)
    return false;
  vt_esl_char16_t* savePos = vt_esl_pos;
  bool previousHasError = vt_esl_has_error;
  uint32_t previousParseError = vt_esl_parse_error;
  bool separator = false;
  while (vt_esl_pos++ < vt_esl_end) {
    vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
    vt_esl_char16_t* targetStart = NULL;
    if (ch == '{' || ch == '[') {
      if (!vt_esl_skipTsBalanced())
        break;
    } else {
      targetStart = vt_esl_pos;
      vt_esl_readToWsOrPunctuator(ch);
      if (vt_esl_pos == targetStart)
        break;
    }
    vt_esl_char16_t* targetEnd = vt_esl_pos;
    ch = vt_esl_commentWhitespace(true);
    if (ch == ',')
      continue;
    if (ch == '=') {
      separator = *(vt_esl_pos + 1) != '=' && *(vt_esl_pos + 1) != '>';
    } else if (ch == ':' || ch == '!' && *(vt_esl_pos + 1) == ':' || ch == ';' || vt_esl_pos > vt_esl_end) {
      separator = true;
    } else if (ch == '[' || !vt_esl_continuesTsTypeAfterLineBreak(ch) && ch != '>') {
      // Postfix arrays and indexed access cannot start on a new line after a
      // complete type. A prefix such as `keyof\n[]` still awaits its operand.
      vt_esl_char16_t* lineBreak = targetEnd;
      while (lineBreak < vt_esl_pos && !vt_esl_isBr(*lineBreak))
        lineBreak++;
      separator = lineBreak < vt_esl_pos &&
        !vt_esl_isTsTypeAnglePrefixContinuation(targetStart, targetEnd, vt_esl_pos, savePos);
    }
    break;
  }
  if (!separator && (vt_esl_tsTypeAngleEnd == NULL || vt_esl_pos > vt_esl_tsTypeAngleEnd))
    vt_esl_tsTypeAngleEnd = vt_esl_pos;
  vt_esl_has_error = previousHasError;
  vt_esl_parse_error = previousParseError;
  vt_esl_pos = savePos;
  return separator;
}
// pos AT a depth-0 comma in a destructuring default; a pure peek. A pattern

// separator must begin one complete binding element before the pattern closer.

static bool vt_esl_isTsBindingPatternSeparator (vt_esl_char16_t close) {
  vt_esl_char16_t* savePos = vt_esl_pos;
  bool previousHasError = vt_esl_has_error;
  uint32_t previousParseError = vt_esl_parse_error;
  bool separator = false;
  vt_esl_pos++;
  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
element:
  if (ch == close) {
    separator = true;
    goto done;
  }
  if (close == ']' && ch == ',') {
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
    goto element;
  }
  if (ch == '.' && *(vt_esl_pos + 1) == '.' && *(vt_esl_pos + 2) == '.') {
    vt_esl_pos += 3;
    ch = vt_esl_commentWhitespace(true);
    goto target;
  }
  if (close == '}') {
    bool shorthand = false;
    if (ch == '[') {
      if (!vt_esl_skipTsBalanced())
        goto done;
      ch = vt_esl_commentWhitespace(true);
    } else if (vt_esl_isQuote(ch)) {
      vt_esl_stringLiteral(ch);
      vt_esl_pos++;
      ch = vt_esl_commentWhitespace(true);
    } else if (ch >= '0' && ch <= '9') {
      ch = *(++vt_esl_pos);
      while ((ch >= '0' && ch <= '9') || ch == '.' || ch == '_' ||
             ch == 'e' || ch == 'E' || ch == 'n' ||
             ch == 'x' || ch == 'X' || ch == 'b' || ch == 'B' || ch == 'o' || ch == 'O' ||
             (ch >= 'a' && ch <= 'f') || (ch >= 'A' && ch <= 'F') ||
             ((ch == '+' || ch == '-') && (*(vt_esl_pos - 1) == 'e' || *(vt_esl_pos - 1) == 'E')))
        ch = *(++vt_esl_pos);
      ch = vt_esl_commentWhitespace(true);
    } else {
      vt_esl_char16_t* keyStart = vt_esl_pos;
      vt_esl_readToWsOrPunctuator(ch);
      if (vt_esl_pos == keyStart)
        goto done;
      shorthand = true;
      ch = vt_esl_commentWhitespace(true);
    }
    if (ch != ':') {
      if (shorthand && ch == ',') {
        vt_esl_pos++;
        ch = vt_esl_commentWhitespace(true);
        goto element;
      }
      separator = shorthand && (ch == '=' || ch == close);
      goto done;
    }
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
  }
target:
  if (ch == '{' || ch == '[') {
    if (!vt_esl_skipTsBalanced())
      goto done;
  } else {
    vt_esl_char16_t* targetStart = vt_esl_pos;
    vt_esl_readToWsOrPunctuator(ch);
    if (vt_esl_pos == targetStart)
      goto done;
  }
  ch = vt_esl_commentWhitespace(true);
  if (ch == ',') {
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
    goto element;
  }
  separator = ch == '=' || ch == close;
done:
  if (!separator && (vt_esl_tsTypeAngleEnd == NULL || vt_esl_pos > vt_esl_tsTypeAngleEnd))
    vt_esl_tsTypeAngleEnd = vt_esl_pos;
  vt_esl_has_error = previousHasError;
  vt_esl_parse_error = previousParseError;
  vt_esl_pos = savePos;
  return separator;
}
// `async <T>() => ...` and `function <T>() {}` put a type parameter list after

// a token that otherwise reads as a value.

static bool vt_esl_isTsTypeParameterPrefixKeyword () {
  if (vt_esl_tsTypeParameterKeywordEnd == NULL || vt_esl_tsTypeParameterKeywordEnd > vt_esl_pos)
    return false;
  vt_esl_char16_t* anglePos = vt_esl_pos;
  vt_esl_pos = vt_esl_tsTypeParameterKeywordEnd;
  vt_esl_tsTypeParameterKeywordEnd = NULL;
  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
  if (ch == '*') {
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
  }
  if (vt_esl_pos != anglePos) {
    vt_esl_char16_t* nameStart = vt_esl_pos;
    vt_esl_readToWsOrPunctuator(ch);
    if (vt_esl_pos == nameStart || vt_esl_commentWhitespace(true) != '<' || vt_esl_pos != anglePos) {
      vt_esl_pos = anglePos;
      return false;
    }
  }
  vt_esl_pos = anglePos;
  return true;
}
static bool vt_esl_isTsCallableTypePrefixKeyword () {
  if (*vt_esl_lastTokenPos == 'w')
    return vt_esl_readPrecedingKeywordn(vt_esl_lastTokenPos, vt_esl_NEW, 3);
  if (*vt_esl_lastTokenPos != 's')
    return false;
  return vt_esl_readPrecedingKeyword1(vt_esl_lastTokenPos - 1, 'a') ||
    vt_esl_readPrecedingKeywordn(vt_esl_lastTokenPos, vt_esl_SATISFIES, 9);
}
static bool vt_esl_isTsAsyncKeyword () {
  vt_esl_char16_t* tokenEnd = vt_esl_lastTokenPos;
  return *tokenEnd == 'c' && tokenEnd - 4 >= vt_esl_source && memcmp(tokenEnd - 3, vt_esl_SYNC, 4 * 2) == 0 &&
    vt_esl_readPrecedingKeyword1(tokenEnd - 4, 'a');
}
// pos AT the char after a balanced `<...>` following `async`; a pure peek.

static bool vt_esl_isTsArrowAfterTypeParameters () {
  vt_esl_char16_t* savePos = vt_esl_pos;
  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
  if (ch != '(' || !vt_esl_skipTsBalanced()) {
    vt_esl_pos = savePos;
    return false;
  }
  ch = vt_esl_commentWhitespace(true);
  if (ch == ':') {
    while (++vt_esl_pos <= vt_esl_end) {
      ch = *vt_esl_pos;
      if (ch == '=' && *(vt_esl_pos + 1) == '>')
        break;
      if (ch == '<' || ch == '(' || ch == '[' || ch == '{') {
        if (!vt_esl_skipTsBalanced())
          break;
        vt_esl_pos--;
      } else if (ch >= '"' && ch <= '`') {
        vt_esl_skipTsTrivia(ch, false);
      }
    }
  }
  bool arrow = *vt_esl_pos == '=' && *(vt_esl_pos + 1) == '>';
  vt_esl_pos = savePos;
  return arrow;
}
static void vt_esl_scanTsTypeAngle (bool arrowPrefix) {
  vt_esl_char16_t* anglePos = vt_esl_pos;
  bool previousHasError = vt_esl_has_error;
  uint32_t previousParseError = vt_esl_parse_error;
  bool valid = vt_esl_skipTsBalanced();
  if (valid && arrowPrefix)
    valid = vt_esl_isTsArrowAfterTypeParameters();
  if (valid && (vt_esl_tsTypeAngleEnd == NULL || vt_esl_pos > vt_esl_tsTypeAngleEnd))
    vt_esl_tsTypeAngleEnd = vt_esl_pos;
  vt_esl_has_error = previousHasError;
  vt_esl_parse_error = previousParseError;
  vt_esl_pos = anglePos;
}
// Resolves a consecutive-angle candidate only when the current comma can be a

// binding separator. The scan is speculative and must not commit lexer errors.

static void vt_esl_resolveTsTypeAngleCandidate (vt_esl_char16_t* candidate) {
  if (candidate >= vt_esl_pos)
    return;
  vt_esl_char16_t* commaPos = vt_esl_pos;
  vt_esl_pos = candidate;
  bool previousHasError = vt_esl_has_error;
  uint32_t previousParseError = vt_esl_parse_error;
  if (vt_esl_skipTsBalanced() && vt_esl_isTsArrowAfterTypeParameters() &&
      (vt_esl_tsTypeAngleEnd == NULL || vt_esl_pos > vt_esl_tsTypeAngleEnd))
    vt_esl_tsTypeAngleEnd = vt_esl_pos;
  vt_esl_has_error = previousHasError;
  vt_esl_parse_error = previousParseError;
  vt_esl_pos = commaPos;
}
// Returns true when an erased TypeScript declaration consumed the statement.

static bool vt_esl_tryParseExportStatement () {
  vt_esl_char16_t* sStartPos = vt_esl_pos;
  vt_esl_Export* prev_export_write_head = vt_esl_export_write_head;
  bool export_clause = false;
  bool export_all = false;
  vt_esl_char16_t* starPos = NULL;

  vt_esl_pos += 6;

  vt_esl_char16_t* curPos = vt_esl_pos;

  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);

  if (vt_esl_pos == curPos && !vt_esl_isPunctuator(ch))
    return false;

  // Only commit the statement start once this is a real export: skipExpression
  // re-enters here for an `export`-prefixed identifier (e.g. `exports`) in an
  // initializer, which would otherwise clobber the start for later bindings.
  vt_esl_export_statement_start = sStartPos;

  // `export type { ... }`, `export type { ... } from` and `export type * as ns
  // from` are type-only re-exports: every name they introduce is a type. The
  // `type` keyword is only the modifier when a clause (`{` or `*`) follows; an
  // identifier after it (`export type T = ...`) is a type alias declaration,
  // handled by tryTsTypeDeclaration alongside `export interface Foo`.
  bool typeOnlyStatement = false;
  if (ch == 't' && vt_esl_isTsTypeKeyword(vt_esl_pos)) {
    vt_esl_char16_t* savePos = vt_esl_pos;
    vt_esl_pos += 4;
    vt_esl_char16_t nextCh = vt_esl_commentWhitespace(true);
    if (nextCh == '{' || nextCh == '*') {
      typeOnlyStatement = true;
      ch = nextCh;
    } else {
      vt_esl_pos = savePos;
      if (vt_esl_tryTsTypeDeclaration(false))
        return true;
    }
  }
  else if (ch == 'i' && vt_esl_tryTsTypeDeclaration(false))
    return true;

  if (ch == '{') {
    export_clause = true;
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
    while (true) {
      bool typeOnlySpecifier = vt_esl_isTsTypeOnlySpecifier(typeOnlyStatement, &ch);
      vt_esl_char16_t* startPos = vt_esl_pos;

      if (!vt_esl_isQuote(ch)) {
        ch = vt_esl_readImportName(ch);
      }
      // export { "identifer" as } from
      // export { "@notid" as } from
      // export { "spa ce" as } from
      // export { " space" as } from
      // export { "space " as } from
      // export { "not~id" as } from
      // export { "%notid" as } from
      // export { "identifer" } from
      // export { "%notid" } from
      else {
        vt_esl_stringLiteral(ch);
        vt_esl_pos++;
      }

      vt_esl_char16_t* endPos = vt_esl_pos;
      vt_esl_commentWhitespace(true);
      vt_esl_Export* before_export = vt_esl_export_write_head;
      ch = vt_esl_readExportAs(startPos, endPos);
      if (typeOnlySpecifier && vt_esl_export_write_head && vt_esl_export_write_head != before_export)
        vt_esl_export_write_head->import_name_ty |= vt_esl_TYPE_ONLY_EXPORT;
      // ,
      if (ch == ',') {
        vt_esl_pos++;
        ch = vt_esl_commentWhitespace(true);
      }
      if (ch == '}')
        break;
      if (vt_esl_pos == startPos || vt_esl_pos > vt_esl_end) {
        vt_esl_syntaxError();
        return false;
      }
    }
    vt_esl_hasModuleSyntax = true; // to handle "export {}"
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
  }
  // export *
  // export * as X
  else if (ch == '*') {
    starPos = vt_esl_pos;
    vt_esl_pos++;
    vt_esl_commentWhitespace(true);
    ch = vt_esl_readExportAs(vt_esl_pos, vt_esl_pos);
    ch = vt_esl_commentWhitespace(true);
    export_all = vt_esl_export_write_head == prev_export_write_head;
  }
  else {
    vt_esl_facade = false;
    // `export declare ...` is an ambient declaration: erased, with its name a
    // type-only export.
    if (ch == 'd' && memcmp(vt_esl_pos + 1, vt_esl_ECLARE, 6 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 7))) {
      vt_esl_pos += 7;
      vt_esl_tsAmbientExportDeclaration();
      return true;
    }
    // `abstract` is a value-level class modifier.
    if (ch == 'a' && memcmp(vt_esl_pos, vt_esl_ABSTRACT, 8 * 2) == 0 && vt_esl_isTsKeywordSeparator(*(vt_esl_pos + 8))) {
      vt_esl_pos += 8;
      ch = vt_esl_commentWhitespace(true);
    }
    if ((ch == 'e' || ch == 'n') && vt_esl_tryTsValueDeclarationName(ch))
      return false;
    switch (ch) {
      // export default ...
      case 'd': {
        const vt_esl_char16_t* startPos = vt_esl_pos;
        vt_esl_pos += 7;
        ch = vt_esl_commentWhitespace(true);
        bool localName = false;
        switch (ch) {
          case 'i': {
            // `export default interface Foo {}`: a type-only default export
            // with the interface name as its local name.
            vt_esl_Export* prev = vt_esl_export_write_head;
            if (vt_esl_tryTsTypeDeclaration(false)) {
              if (vt_esl_export_write_head != prev) {
                vt_esl_export_write_head->start = startPos;
                vt_esl_export_write_head->vt_esl_end = startPos + 7;
              }
              else {
                vt_esl_addExport(startPos, startPos + 7, NULL, NULL);
                vt_esl_export_write_head->import_name_ty |= vt_esl_TYPE_ONLY_EXPORT;
              }
              return true;
            }
            break;
          }
          // export default async? function*? name? (){}
          case 'a':
            if (memcmp(vt_esl_pos + 1, vt_esl_SYNC, 4 * 2) == 0 && vt_esl_isWsNotBr(*(vt_esl_pos + 5))) {
              vt_esl_pos += 5;
              ch = vt_esl_commentWhitespace(false);
            }
            else {
              break;
            }
          // fallthrough
          case 'f':
            if (memcmp(vt_esl_pos + 1, vt_esl_UNCTION, 7 * 2) == 0 && (vt_esl_isBrOrWs(*(vt_esl_pos + 8)) || *(vt_esl_pos + 8) == '*' || *(vt_esl_pos + 8) == '(')) {
              vt_esl_pos += 8;
              ch = vt_esl_commentWhitespace(true);
              if (ch == '*') {
                vt_esl_pos++;
                ch = vt_esl_commentWhitespace(true);
              }
              if (ch == '(') {
                break;
              }
              localName = true;
            }
            break;
          case 'c':
            // export default class name? {}
            if (memcmp(vt_esl_pos + 1, vt_esl_LASS, 4 * 2) == 0 && (vt_esl_isBrOrWs(*(vt_esl_pos + 5)) || *(vt_esl_pos + 5) == '{')) {
              vt_esl_pos += 5;
              ch = vt_esl_commentWhitespace(true);
              if (ch == '{') {
                break;
              }
              localName = true;
            }
            break;
        }
        if (localName) {
          const vt_esl_char16_t* localStartPos = vt_esl_pos;
          vt_esl_readToWsOrPunctuator(ch);
          if (vt_esl_pos > localStartPos) {
            vt_esl_addExport(startPos, startPos + 7, localStartPos, vt_esl_pos);
            vt_esl_pos--;
            return false;
          }
        }
        vt_esl_addExport(startPos, startPos + 7, NULL, NULL);
        vt_esl_pos = (vt_esl_char16_t*)(startPos + 6);
        return false;
      }
      // export async? function*? name () {
      case 'a':
        vt_esl_pos += 5;
        vt_esl_commentWhitespace(false);
      // fallthrough
      case 'f':
        vt_esl_pos += 8;
        ch = vt_esl_commentWhitespace(true);
        if (ch == '*') {
          vt_esl_pos++;
          ch = vt_esl_commentWhitespace(true);
        }
        const vt_esl_char16_t* startPos = vt_esl_pos;
        ch = vt_esl_readToWsOrPunctuator(ch);
        vt_esl_addExport(startPos, vt_esl_pos, startPos, vt_esl_pos);
        vt_esl_pos--;
        return false;

      // export class name ...
      case 'c':
        if (memcmp(vt_esl_pos + 1, vt_esl_LASS, 4 * 2) == 0 && vt_esl_isBrOrWsOrPunctuatorNotDot(*(vt_esl_pos + 5))) {
          vt_esl_pos += 5;
          ch = vt_esl_commentWhitespace(true);
          const vt_esl_char16_t* startPos = vt_esl_pos;
          ch = vt_esl_readToWsOrPunctuator(ch);
          vt_esl_addExport(startPos, vt_esl_pos, startPos, vt_esl_pos);
          vt_esl_pos--;
          return false;
        }
        vt_esl_pos += 2;
      // fallthrough

      // export var/let/const binding (, binding)*  — each binding is an
      // identifier or a destructuring pattern, optionally `= initializer`.
      // Initializers and defaults are skipped expression-aware (see
      // skipExpression) so a comma inside them does not split the binding list,
      // and the list ends at ';', EOF or an ASI line break — never reading into
      // the following statement.
      case 'v':
      case 'l': {
        vt_esl_pos += 3;
        vt_esl_facade = false;
        ch = vt_esl_commentWhitespace(true);
        // `export const enum E`: the runtime value name, not a binding list.
        if ((ch == 'e' || ch == 'n') && vt_esl_tryTsValueDeclarationName(ch))
          return false;
        // Annotations and initializers tokenize in the main loop, which hands
        // each proven separator back to the list.
        vt_esl_pos--;
        vt_esl_resumeTsExportBindingList();
        return false;
      }

      default:
        return false;
    }
  }

  // A statement-level `export type` marks every name it introduced (the brace
  // and `* as ns` forms reach here); inline per-specifier `type` is marked at
  // the specifier site instead.
  if (typeOnlyStatement) {
    for (vt_esl_Export* exprt = prev_export_write_head == NULL ? vt_esl_first_export : prev_export_write_head->next; exprt != NULL; exprt = exprt->next)
      exprt->import_name_ty |= vt_esl_TYPE_ONLY_EXPORT;
  }

  // from ...
  if (ch == 'f' && memcmp(vt_esl_pos + 1, vt_esl_ROM, 3 * 2) == 0) {
    vt_esl_pos += 4;
    vt_esl_readImportString(sStartPos, vt_esl_commentWhitespace(true), false);
    // A missing specifier leaves no import record to attach the star to.
    if (vt_esl_has_error)
      return false;
    if (export_all) {
      vt_esl_import_write_head->import_ty = vt_esl_StaticReexportStar;
      vt_esl_addExport(starPos, starPos + 1, NULL, NULL);
      vt_esl_export_write_head->export_ty = vt_esl_ReexportAll;
      if (typeOnlyStatement)
        vt_esl_export_write_head->import_name_ty |= vt_esl_TYPE_ONLY_EXPORT;
    }
    // `export type { A } from 'm'` re-exports types only, so the module import
    // it generates is itself type-only.
    if (typeOnlyStatement && vt_esl_import_write_head)
      vt_esl_import_write_head->type_only = true;

    uint32_t import_index = vt_esl_import_count - 1;
    // There were no local names.
    for (vt_esl_Export* exprt = prev_export_write_head == NULL ? vt_esl_first_export : prev_export_write_head->next; exprt != NULL; exprt = exprt->next) {
      exprt->import_index = import_index;
      if (exprt->export_ty != vt_esl_ReexportAll) {
        exprt->export_ty = vt_esl_Reexport;
        exprt->import_name_ty = (exprt->import_name_ty & vt_esl_TYPE_ONLY_EXPORT) |
          (exprt->local_start == NULL ? vt_esl_NamespaceImport : vt_esl_NamedImport);
      }
    }
  }
  else {
    if (export_clause) {
      // import_index doubles as the hash slot until the export resolves. Hashing
      // here rather than in the clause scan skips the names of a `from` clause,
      // and rather than at resolve time keeps the name text cache-hot.
      for (vt_esl_Export* exprt = prev_export_write_head == NULL ? vt_esl_first_export : prev_export_write_head->next; exprt != NULL; exprt = exprt->next) {
        exprt->export_ty = vt_esl_Pending;
        vt_esl_pending_export_count++;
      }
    }
    vt_esl_pos--;
  }
  return false;
}
// '0'-'9' have bit 6 clear and 'A'-'F' / 'a'-'f' have it set, so the low nibble

// plus 9 for the letters covers all three ranges without a branch.

static inline __attribute__((always_inline)) uint32_t vt_esl_hexValue (vt_esl_char16_t ch) {
  return (ch & 0xF) + (ch >> 6) * 9;
}
static uint32_t vt_esl_readIdentifierCodePoint (
  const vt_esl_char16_t** cursor,
  const vt_esl_char16_t* identifier_end
) {
  const vt_esl_char16_t* cur = *cursor;
  uint32_t code_point = *cur++;

  if (code_point == '\\') {
    const vt_esl_char16_t* escaped_start = cur;
    if (cur >= identifier_end || *cur++ != 'u') {
      *cursor = escaped_start;
      return code_point;
    }

    if (cur < identifier_end && *cur == '{') {
      code_point = 0;
      cur++;
      while (cur < identifier_end && *cur != '}')
        code_point = code_point * 16 + vt_esl_hexValue(*cur++);
      if (cur == identifier_end) {
        *cursor = escaped_start;
        return '\\';
      }
      cur++;
    }
    else {
      if (identifier_end - cur < 4) {
        *cursor = escaped_start;
        return '\\';
      }
      code_point = vt_esl_hexValue(*cur++);
      for (uint32_t i = 1; i < 4; i++)
        code_point = code_point * 16 + vt_esl_hexValue(*cur++);
      if (
        code_point >= 0xD800 && code_point <= 0xDBFF &&
        cur + 6 <= identifier_end &&
        cur[0] == '\\' && cur[1] == 'u' && cur[2] != '{'
      ) {
        uint32_t low = vt_esl_hexValue(cur[2]);
        for (uint32_t i = 3; i < 6; i++)
          low = low * 16 + vt_esl_hexValue(cur[i]);
        if (low >= 0xDC00 && low <= 0xDFFF) {
          code_point = 0x10000 + ((code_point - 0xD800) << 10) + low - 0xDC00;
          cur += 6;
        }
      }
    }
  }
  else if (code_point >= 0xD800 && code_point <= 0xDBFF && cur < identifier_end) {
    uint32_t low = *cur;
    if (low >= 0xDC00 && low <= 0xDFFF) {
      code_point = 0x10000 + ((code_point - 0xD800) << 10) + low - 0xDC00;
      cur++;
    }
  }

  *cursor = cur;
  return code_point;
}
static bool vt_esl_identifierNameEqual (
  const vt_esl_char16_t* a_start,
  const vt_esl_char16_t* a_end,
  const vt_esl_char16_t* b_start,
  const vt_esl_char16_t* b_end
) {
  if (a_end - a_start == b_end - b_start && memcmp(a_start, b_start, (a_end - a_start) * 2) == 0)
    return true;

  while (a_start < a_end && b_start < b_end) {
    if (vt_esl_readIdentifierCodePoint(&a_start, a_end) != vt_esl_readIdentifierCodePoint(&b_start, b_end))
      return false;
  }
  return a_start == a_end && b_start == b_end;
}
static inline __attribute__((always_inline)) uint32_t vt_esl_updateIdentifierHash (uint32_t hash, uint32_t code_point) {
  hash += code_point;
  hash += hash << 10;
  return hash ^ hash >> 6;
}
static inline __attribute__((always_inline)) uint32_t vt_esl_finalizeIdentifierHash (uint32_t hash) {
  hash += hash << 3;
  hash ^= hash >> 11;
  return hash + (hash << 15);
}
static uint32_t vt_esl_escapedIdentifierNameHash (const vt_esl_char16_t* start, const vt_esl_char16_t* identifier_end) {
  uint32_t hash = 0;
  while (start < identifier_end)
    hash = vt_esl_updateIdentifierHash(hash, vt_esl_readIdentifierCodePoint(&start, identifier_end));
  return vt_esl_finalizeIdentifierHash(hash);
}
// `\u{61}` and `a` are the same binding, so an escaped or astral name has to hash

// by code point. Plain names take the code unit loop and skip that machinery.

static uint32_t vt_esl_identifierNameHash (const vt_esl_char16_t* start, const vt_esl_char16_t* identifier_end) {
  uint32_t hash = 0;
  for (const vt_esl_char16_t* cursor = start; cursor < identifier_end; cursor++) {
    vt_esl_char16_t ch = *cursor;
    if (ch == '\\' || ch >= 0xD800 && ch <= 0xDBFF)
      return vt_esl_escapedIdentifierNameHash(start, identifier_end);
    hash = vt_esl_updateIdentifierHash(hash, ch);
  }
  return vt_esl_finalizeIdentifierHash(hash);
}
static void vt_esl_resolveExport (
  vt_esl_Export* exprt,
  const vt_esl_char16_t* import_start,
  const vt_esl_char16_t* import_end,
  enum vt_esl_ExportImportNameType import_name_ty,
  uint32_t import_index
) {
  exprt->local_start = import_start;
  exprt->local_end = import_end;
  exprt->import_index = import_index;
  exprt->import_name_ty = (exprt->import_name_ty & vt_esl_TYPE_ONLY_EXPORT) | import_name_ty;
  exprt->export_ty = vt_esl_Reexport;
  vt_esl_pending_export_count--;
}
// Bindings are not stored. The main-loop pass only skips the clause; the deferred

// pass re-reads it against the pending-export table, so a module without detached

// exports pays nothing for the analysis.

static void vt_esl_resolveBinding (
  const vt_esl_char16_t* local_start,
  const vt_esl_char16_t* local_end,
  const vt_esl_char16_t* import_start,
  const vt_esl_char16_t* import_end,
  enum vt_esl_ExportImportNameType import_name_ty,
  uint32_t import_index,
  bool type_only
) {
  if (vt_esl_export_buckets == NULL)
    return;
  uint32_t binding_hash = vt_esl_identifierNameHash(local_start, local_end);
  // resolveExport() overwrites the hash and the name it matched on, but never
  // the chain, so resolved entries stay walkable for the rest of the bucket.
  for (
    vt_esl_Export* exprt = vt_esl_export_buckets[binding_hash & vt_esl_export_bucket_mask];
    exprt != NULL;
    exprt = exprt->bucket_next
  ) {
    if (exprt->export_ty != vt_esl_Pending || exprt->import_index != binding_hash)
      continue;
    if (type_only && !(exprt->import_name_ty & vt_esl_TYPE_ONLY_EXPORT))
      continue;
    if (vt_esl_identifierNameEqual(exprt->local_start, exprt->local_end, local_start, local_end))
      vt_esl_resolveExport(exprt, import_start, import_end, import_name_ty, import_index);
  }
}
// Finds the clause end without tokenizing it, by stepping over the only

// constructs that can hide a '}' from a straight scan.

static vt_esl_char16_t vt_esl_skipImportClause () {
  while (vt_esl_pos <= vt_esl_end) {
    vt_esl_char16_t ch = *vt_esl_pos;
    if (ch == '}')
      return ch;
    if (vt_esl_isQuote(ch)) {
      vt_esl_stringLiteral(ch);
    }
    else if (ch == '/') {
      vt_esl_char16_t next_ch = *(vt_esl_pos + 1);
      if (next_ch == '/')
        vt_esl_lineComment();
      else if (next_ch == '*')
        vt_esl_blockComment(true);
    }
    else if (ch == '\\' && vt_esl_skipBracedEscape() < 0) {
      vt_esl_syntaxError();
      return '\0';
    }
    vt_esl_pos++;
  }
  return '\0';
}
static vt_esl_char16_t vt_esl_collectNamedImportBindings (uint32_t import_index, bool type_only_statement);
// The main loop only needs to know where the clause ends. Binding structure is

// worth reading in the deferred pass, which is also the only caller holding a

// table to resolve it against, so a table is what selects the reader.

static vt_esl_char16_t vt_esl_readImportClause (uint32_t import_index, bool type_only_statement) {
  vt_esl_has_import_bindings = true;
  return vt_esl_export_buckets == NULL
    ? vt_esl_skipImportClause()
    : vt_esl_collectNamedImportBindings(import_index, type_only_statement);
}
static vt_esl_char16_t vt_esl_collectNamedImportBindings (uint32_t import_index, bool type_only_statement) {
  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);

  while (ch != '}' && vt_esl_pos <= vt_esl_end) {
    bool typeOnly = vt_esl_isTsTypeOnlySpecifier(type_only_statement, &ch);
    const vt_esl_char16_t* import_start;
    const vt_esl_char16_t* import_end;
    if (vt_esl_isQuote(ch)) {
      import_start = vt_esl_pos;
      vt_esl_stringLiteral(ch);
      vt_esl_pos++;
      import_end = vt_esl_pos;
      ch = *vt_esl_pos;
    }
    else {
      import_start = vt_esl_pos;
      ch = vt_esl_readImportName(ch);
      // Not a binding start, so the clause is malformed. Skipping the code unit
      // keeps the scan advancing instead of re-reading it forever.
      if (vt_esl_pos == import_start) {
        vt_esl_pos++;
        ch = vt_esl_commentWhitespace(true);
        continue;
      }
      import_end = vt_esl_pos;
    }
    ch = vt_esl_commentWhitespace(true);

    const vt_esl_char16_t* local_start = import_start;
    const vt_esl_char16_t* local_end = import_end;
    // Anything that cannot continue an identifier ends the `as` keyword, so
    // `a as/*c*/b` renames just like `a as b` does. U+00A0 is ES whitespace
    // despite passing the >= 128 identifier test.
    if (ch == 'a' && *(vt_esl_pos + 1) == 's' && (!vt_esl_isIdentifierCodeUnit(*(vt_esl_pos + 2)) || vt_esl_isBrOrWs(*(vt_esl_pos + 2)))) {
      vt_esl_pos += 2;
      ch = vt_esl_commentWhitespace(true);
      local_start = vt_esl_pos;
      ch = vt_esl_readImportName(ch);
      local_end = vt_esl_pos;
    }

    vt_esl_resolveBinding(local_start, local_end, import_start, import_end, vt_esl_NamedImport, import_index, typeOnly);
    ch = vt_esl_commentWhitespace(true);
    if (ch == ',') {
      vt_esl_pos++;
      ch = vt_esl_commentWhitespace(true);
    }
  }
  return ch;
}
static void vt_esl_collectNamespaceImportBinding (
  uint32_t import_index,
  enum vt_esl_ExportImportNameType import_name_ty,
  bool type_only
) {
  vt_esl_pos++;
  vt_esl_commentWhitespace(true);
  vt_esl_pos += 2;
  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
  const vt_esl_char16_t* local_start = vt_esl_pos;
  vt_esl_readImportName(ch);
  vt_esl_resolveBinding(local_start, vt_esl_pos, NULL, NULL, import_name_ty, import_index, type_only);
}
static void vt_esl_collectStaticImportBindings (
  vt_esl_char16_t ch,
  int phase_keyword,
  uint32_t import_index,
  bool type_only_statement
) {
  vt_esl_has_import_bindings = true;
  if (phase_keyword == 1) {
    const vt_esl_char16_t* local_start = vt_esl_pos;
    vt_esl_readImportName(ch);
    vt_esl_resolveBinding(local_start, vt_esl_pos, NULL, NULL, vt_esl_SourceImport, import_index, false);
    return;
  }

  if (phase_keyword == 2) {
    vt_esl_collectNamespaceImportBinding(import_index, vt_esl_NamespaceImport, false);
    return;
  }

  if (ch != '{' && ch != '*') {
    const vt_esl_char16_t* local_start = vt_esl_pos;
    ch = vt_esl_readImportName(ch);
    vt_esl_resolveBinding(local_start, vt_esl_pos, NULL, NULL, vt_esl_DefaultImport, import_index, type_only_statement);
    ch = vt_esl_commentWhitespace(true);
    if (ch != ',')
      return;
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
  }

  if (ch == '{') {
    vt_esl_pos++;
    vt_esl_readImportClause(import_index, type_only_statement);
  }
  else if (ch == '*')
    vt_esl_collectNamespaceImportBinding(import_index, vt_esl_NamespaceImport, type_only_statement);
}
// The table lives in the analysis arena, so a module without detached exports

// never reserves it.

static void vt_esl_collectStaticImportBindingsFromRecord (vt_esl_Import* impt, uint32_t import_index) {
  vt_esl_pos = (vt_esl_char16_t*)impt->statement_start + 6;
  vt_esl_char16_t ch = vt_esl_commentWhitespace(true);
  bool typeOnly = impt->type_only;
  if (typeOnly) {
    vt_esl_pos += 4;
    ch = vt_esl_commentWhitespace(true);
  }

  if (impt->import_ty == vt_esl_StaticSourcePhase) {
    vt_esl_pos += 6;
    ch = vt_esl_commentWhitespace(true);
    vt_esl_collectStaticImportBindings(ch, 1, import_index, false);
  }
  else if (impt->import_ty == vt_esl_StaticDeferPhase) {
    vt_esl_pos += 5;
    ch = vt_esl_commentWhitespace(true);
    vt_esl_collectStaticImportBindings(ch, 2, import_index, false);
  }
  else if (!vt_esl_isQuote(ch)) {
    vt_esl_collectStaticImportBindings(ch, 0, import_index, typeOnly);
  }
}
// A clause export that no import binding claimed is a local export after all.

static inline __attribute__((always_inline)) void vt_esl_markExportLocal (vt_esl_Export* exprt) {
  exprt->export_ty = vt_esl_Direct;
  exprt->import_index = -1;
}
static void vt_esl_resolvePendingExports () {
  // With no import clause in the module there is nothing a pending export could
  // resolve against, so the table would be allocated, zeroed and swept for
  // nothing.
  if (!vt_esl_has_import_bindings) {
    for (vt_esl_Export* exprt = vt_esl_first_export; exprt != NULL; exprt = exprt->next)
      if (exprt->export_ty == vt_esl_Pending)
        vt_esl_markExportLocal(exprt);
    return;
  }

  vt_esl_export_bucket_count = 4;
  while (vt_esl_export_bucket_count < vt_esl_pending_export_count * 2)
    vt_esl_export_bucket_count <<= 1;
  vt_esl_export_bucket_mask = vt_esl_export_bucket_count - 1;
  size_t export_bucket_size = vt_esl_export_bucket_count * sizeof(vt_esl_Export*);
  vt_esl_ensureAnalysisCapacity(export_bucket_size);
  if (vt_esl_has_error)
    return;
  vt_esl_export_buckets = (vt_esl_Export**)vt_esl_analysis_head;
  vt_esl_analysis_head += export_bucket_size;
  // volatile keeps this a store loop: memset is a libc symbol the asm.js build
  // strips (build/combine-asm.mjs).
  for (uint32_t i = 0; i < vt_esl_export_bucket_count; i++)
    ((vt_esl_Export* volatile*)vt_esl_export_buckets)[i] = NULL;

  // Chained rather than open addressed: names repeat in a clause without being
  // legal, and probing for a free slot makes that quadratic. Prepending costs no
  // comparison at all, and a bucket a name shares stays one walk to resolve.
  for (vt_esl_Export* exprt = vt_esl_first_export; exprt != NULL; exprt = exprt->next) {
    if (exprt->export_ty != vt_esl_Pending)
      continue;
    // Hashed here rather than at the clause: a module with no import clause
    // never builds the table and never needs the name hashed at all.
    exprt->import_index = vt_esl_identifierNameHash(exprt->local_start, exprt->local_end);
    uint32_t bucket_index = exprt->import_index & vt_esl_export_bucket_mask;
    exprt->bucket_next = vt_esl_export_buckets[bucket_index];
    vt_esl_export_buckets[bucket_index] = exprt;
  }

  vt_esl_char16_t* parse_end = vt_esl_pos;
  uint32_t import_index = 0;
  for (vt_esl_Import* impt = vt_esl_first_import; impt != NULL; impt = impt->next, import_index++) {
    // `export … from` records share the Import shape but carry no local bindings.
    if (impt->dynamic == vt_esl_STANDARD_IMPORT && *impt->statement_start == 'i')
      vt_esl_collectStaticImportBindingsFromRecord(impt, import_index);
    if (vt_esl_pending_export_count == 0)
      break;
  }
  vt_esl_pos = parse_end;

  // resolveExport() keeps the count, so a fully resolved table skips this.
  if (vt_esl_pending_export_count != 0) {
    for (uint32_t i = 0; i < vt_esl_export_bucket_count; i++)
      for (vt_esl_Export* exprt = vt_esl_export_buckets[i]; exprt != NULL; exprt = exprt->bucket_next)
        if (exprt->export_ty == vt_esl_Pending)
          vt_esl_markExportLocal(exprt);
  }
  // The table is what tells the clause reader to resolve, so it must not outlive
  // this pass into the next parse's main loop.
  vt_esl_export_buckets = NULL;
}
static vt_esl_char16_t vt_esl_readExportAs (vt_esl_char16_t* startPos, vt_esl_char16_t* endPos) {
  vt_esl_char16_t ch = *vt_esl_pos;
  vt_esl_char16_t* localStartPos = startPos == endPos ? NULL : startPos;
  vt_esl_char16_t* localEndPos = startPos == endPos ? NULL : endPos;

  if (ch == 'a') {
    vt_esl_pos += 2;
    ch = vt_esl_commentWhitespace(true);
    startPos = vt_esl_pos;

    if (!vt_esl_isQuote(ch)) {
      ch = vt_esl_readImportName(ch);
    }
    // export { mod as "identifer" } from
    // export { mod as "@notid" } from
    // export { mod as "spa ce" } from
    // export { mod as " space" } from
    // export { mod as "space " } from
    // export { mod as "not~id" } from
    // export { mod as "%notid" } from
    else {
      vt_esl_stringLiteral(ch);
      vt_esl_pos++;
    }

    endPos = vt_esl_pos;

    ch = vt_esl_commentWhitespace(true);
  }

  if (vt_esl_pos != startPos)
    vt_esl_addExport(startPos, endPos, localStartPos, localEndPos);
  return ch;
}
static void vt_esl_readImportString (const vt_esl_char16_t* ss, vt_esl_char16_t ch, int phase_keyword) {
  const vt_esl_char16_t* startPos = vt_esl_pos + 1;
  if (ch == '\'') {
    vt_esl_stringLiteral(ch);
  }
  else if (ch == '"') {
    vt_esl_stringLiteral(ch);
  }
  else {
    vt_esl_syntaxError();
    return;
  }
  vt_esl_addImport(ss, startPos, vt_esl_pos, vt_esl_STANDARD_IMPORT);
  if (phase_keyword > 0) {
    vt_esl_import_write_head->import_ty = phase_keyword == 1 ? vt_esl_StaticSourcePhase : vt_esl_StaticDeferPhase;
  }
  vt_esl_pos++;
  ch = vt_esl_commentWhitespace(true);
  if (!(ch == 'w' && *(vt_esl_pos + 1) == 'i' && *(vt_esl_pos + 2) == 't' && *(vt_esl_pos + 3) == 'h')) {
    vt_esl_pos--;
    return;
  }
  vt_esl_char16_t* attrIndex = vt_esl_pos;
  vt_esl_pos += 4;
  ch = vt_esl_commentWhitespace(true);
  if (ch != '{') {
    vt_esl_pos = attrIndex;
    return;
  }
  const vt_esl_char16_t* attrStart = vt_esl_pos;
  vt_esl_Attribute* attr_write_head = NULL;
  vt_esl_pos++;
  while (true) {
    ch = vt_esl_commentWhitespace(true);
    if (ch == '}')
      break;
    const vt_esl_char16_t* key_start;
    const vt_esl_char16_t* key_end;
    if (ch == '\'') {
      key_start = vt_esl_pos;
      vt_esl_stringLiteral(ch);
      key_end = vt_esl_pos + 1;
      vt_esl_pos++;
      ch = vt_esl_commentWhitespace(true);
    }
    else if (ch == '"') {
      key_start = vt_esl_pos;
      vt_esl_stringLiteral(ch);
      key_end = vt_esl_pos + 1;
      vt_esl_pos++;
      ch = vt_esl_commentWhitespace(true);
    }
    else {
      key_start = vt_esl_pos;
      ch = vt_esl_readToWsOrPunctuator(ch);
      key_end = vt_esl_pos;
      if (ch != ':')
        ch = vt_esl_commentWhitespace(true);
    }
    if (ch != ':') {
      vt_esl_pos = attrIndex;
      return;
    }
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
    const vt_esl_char16_t* value_start;
    const vt_esl_char16_t* value_end;
    if (ch == '\'') {
      value_start = vt_esl_pos;
      vt_esl_stringLiteral(ch);
      value_end = vt_esl_pos + 1;
    }
    else if (ch == '"') {
      value_start = vt_esl_pos;
      vt_esl_stringLiteral(ch);
      value_end = vt_esl_pos + 1;
    }
    else {
      vt_esl_pos = attrIndex;
      return;
    }
    vt_esl_ensureAnalysisCapacity(sizeof(vt_esl_Attribute));
    vt_esl_Attribute* attr = (vt_esl_Attribute*)(vt_esl_analysis_head);
    vt_esl_analysis_head = vt_esl_analysis_head + sizeof(vt_esl_Attribute);
    attr->key_start = key_start;
    attr->key_end = key_end;
    attr->value_start = value_start;
    attr->value_end = value_end;
    attr->next = NULL;
    if (attr_write_head == NULL)
      vt_esl_import_write_head->attributes = attr;
    else
      attr_write_head->next = attr;
    attr_write_head = attr;
    vt_esl_pos++;
    ch = vt_esl_commentWhitespace(true);
    if (ch == ',') {
      vt_esl_pos++;
      continue;
    }
    if (ch == '}')
      break;
    vt_esl_pos = attrIndex;
    return;
  }
  vt_esl_import_write_head->attr_index = attrStart;
  vt_esl_import_write_head->statement_end = vt_esl_pos + 1;
}
static vt_esl_char16_t vt_esl_commentWhitespace (bool br) {
  vt_esl_char16_t ch;
  do {
    ch = *vt_esl_pos;
    if (ch == '/') {
      vt_esl_char16_t next_ch = *(vt_esl_pos + 1);
      if (next_ch == '/')
        vt_esl_lineComment();
      else if (next_ch == '*')
        vt_esl_blockComment(br);
      else
        return ch;
    }
    else if (br ? !vt_esl_isBrOrWs(ch) : !vt_esl_isWsNotBr(ch)) {
      return ch;
    }
  } while (vt_esl_pos++ < vt_esl_end);
  return ch;
}
static inline __attribute__((always_inline)) void vt_esl_templateStringScalar () {
  while (vt_esl_pos++ < vt_esl_end) {
    vt_esl_char16_t ch = *vt_esl_pos;
    if (ch == '$' && *(vt_esl_pos + 1) == '{') {
      vt_esl_pos++;
      vt_esl_pushOpenToken(vt_esl_TemplateBrace, vt_esl_pos);
      return;
    }
    if (ch == '`') {
      if (vt_esl_openTokenStack[--vt_esl_openTokenDepth].token != vt_esl_Template)
        vt_esl_syntaxError();
      // The specifier template just closed. Note its closing backtick and stop
      // recording (depth back to 0); finalization keeps the spans only if this
      // backtick is the last token of the argument.
      if (vt_esl_dynamicImportStackDepth > 0) {
        vt_esl_Import* cur_dynamic_import = vt_esl_dynamicImportStack[vt_esl_dynamicImportStackDepth - 1];
        if (cur_dynamic_import->specifier_template_depth == vt_esl_openTokenDepth + 1) {
          cur_dynamic_import->template_close = vt_esl_pos;
          cur_dynamic_import->specifier_template_depth = 0;
        }
      }
      return;
    }
    if (ch == '\\')
      vt_esl_pos++;
  }
  vt_esl_syntaxError();
}
static void vt_esl_templateString () {
  vt_esl_templateStringScalar();
}
// pos AT the opening backtick. A no-substitution template literal (no ${...})

// is a constant string, so a dynamic import can record it as a safe specifier.

// On success consumes it, leaves pos AT the closing backtick and returns true.

// On a substitution or EOF restores pos and returns false, leaving the literal

// to the main loop's template handling.

static inline __attribute__((always_inline)) bool vt_esl_noSubstitutionTemplateScalar () {
  vt_esl_char16_t* startPos = vt_esl_pos;
  vt_esl_template_raw_cr = false;
  while (vt_esl_pos++ < vt_esl_end) {
    vt_esl_char16_t ch = *vt_esl_pos;
    if (ch == '`')
      return true;
    if (ch == '\\') {
      vt_esl_pos++;
      continue;
    }
    if (ch == '\r')
      vt_esl_template_raw_cr = true;
    if (ch == '$' && *(vt_esl_pos + 1) == '{')
      break;
  }
  vt_esl_pos = startPos;
  return false;
}
static bool vt_esl_noSubstitutionTemplate () {
  return vt_esl_noSubstitutionTemplateScalar();
}
static void vt_esl_blockComment (bool br) {
  vt_esl_pos++;
  // br is loop invariant and a comment body is scanned one character at a time,
  // so the line-break exit is hoisted out rather than tested on every one.
  if (br) {
    while (vt_esl_pos++ < vt_esl_end) {
      if (*vt_esl_pos == '*' && *(vt_esl_pos + 1) == '/') {
        vt_esl_pos++;
        return;
      }
    }
    return;
  }
  while (vt_esl_pos++ < vt_esl_end) {
    vt_esl_char16_t ch = *vt_esl_pos;
    if (vt_esl_isBr(ch))
      return;
    if (ch == '*' && *(vt_esl_pos + 1) == '/') {
      vt_esl_pos++;
      return;
    }
  }
}
static void vt_esl_lineComment () {
  while (vt_esl_pos++ < vt_esl_end) {
    vt_esl_char16_t ch = *vt_esl_pos;
    if (ch == '\n' || ch == '\r')
      return;
  }
}
static void vt_esl_stringLiteral (vt_esl_char16_t quote) {
  while (vt_esl_pos++ < vt_esl_end) {
    vt_esl_char16_t ch = *vt_esl_pos;
    if (ch == quote)
      return;
    if (ch == '\\') {
      ch = *++vt_esl_pos;
      if (ch == '\r' && *(vt_esl_pos + 1) == '\n')
        vt_esl_pos++;
    }
    else if (vt_esl_isBr(ch))
      break;
  }
  vt_esl_syntaxError();
}
static vt_esl_char16_t vt_esl_regexCharacterClass () {
  while (vt_esl_pos++ < vt_esl_end) {
    vt_esl_char16_t ch = *vt_esl_pos;
    if (ch == ']')
      return ch;
    if (ch == '\\')
      vt_esl_pos++;
    else if (ch == '\n' || ch == '\r')
      break;
  }
  vt_esl_syntaxError();
  return '\0';
}
static void vt_esl_regularExpression () {
  while (vt_esl_pos++ < vt_esl_end) {
    vt_esl_char16_t ch = *vt_esl_pos;
    if (ch == '/')
      return;
    if (ch == '[')
      ch = vt_esl_regexCharacterClass();
    else if (ch == '\\')
      vt_esl_pos++;
    else if (ch == '\n' || ch == '\r')
      break;
  }
  vt_esl_syntaxError();
}
static vt_esl_char16_t vt_esl_readToWsOrPunctuator (vt_esl_char16_t ch) {
  do {
    while (ch == '\\') {
      int escape = vt_esl_skipBracedEscape();
      if (escape < 0)
        return '\0';
      if (escape == 0)
        break;
      ch = *(++vt_esl_pos);
    }
    if (vt_esl_isBrOrWs(ch) || vt_esl_isPunctuator(ch))
      return ch;
  } while (ch = *(++vt_esl_pos));
  return ch;
}
// Note: non-asii BR and whitespace checks omitted for perf / footprint

// if there is a significant user need this can be reconsidered

static bool vt_esl_isBr (vt_esl_char16_t c) {
  return c == '\r' || c == '\n';
}
static bool vt_esl_isWsNotBr (vt_esl_char16_t c) {
  return c == 9 || c == 11 || c == 12 || c == 32 || c == 160;
}
static bool vt_esl_isBrOrWs (vt_esl_char16_t c) {
  // (c - 9) < 5 is the 9..13 range as one unsigned compare: fewer wasm ops than
  // `c > 8 && c < 14` at every inlined copy of this hot helper.
  return (vt_esl_char16_t)(c - 9) < 5 || c == 32 || c == 160;
}
static bool vt_esl_isBrOrWsOrPunctuatorNotDot (vt_esl_char16_t c) {
  return c > 8 && c < 14 || c == 32 || c == 160 || vt_esl_isPunctuator(c) && c != '.';
}
static bool vt_esl_isBrOrWsOrPunctuatorOrSpreadNotDot (vt_esl_char16_t* c) {
  return *c > 8 && *c < 14 || *c == 32 || *c == 160 || vt_esl_isPunctuator(*c) && (vt_esl_isSpread(c) || *c != '.');
}
// The open paren of `for (` or `for await (`.

static bool vt_esl_isForHeader () {
  if (vt_esl_openTokenDepth == 0 || vt_esl_openTokenStack[vt_esl_openTokenDepth - 1].token != vt_esl_AnyParen)
    return false;
  vt_esl_char16_t* curPos = vt_esl_openTokenStack[vt_esl_openTokenDepth - 1].vt_esl_pos;
  if (*curPos == 't' && vt_esl_readPrecedingKeywordn(curPos - 1, vt_esl_AWAI, 4)) {
    curPos -= 5;
    while (curPos > vt_esl_source && vt_esl_isBrOrWs(*curPos))
      curPos--;
  }
  return vt_esl_readPrecedingKeywordn(curPos, vt_esl_FOR, 3);
}
// Detects var, let, const and `await using`, after which `of` is a binding

// name. A lone `using` is an identifier in `for (using of xs)`.

static bool vt_esl_isDeclarationKeyword (vt_esl_char16_t* vt_esl_pos) {
  switch (*vt_esl_pos) {
    case 'r':
      return *(vt_esl_pos - 1) == 'a' && vt_esl_readPrecedingKeyword1(vt_esl_pos - 2, 'v');
    case 't':
      return *(vt_esl_pos - 1) == 'e' && vt_esl_readPrecedingKeyword1(vt_esl_pos - 2, 'l') ||
          *(vt_esl_pos - 1) == 's' && *(vt_esl_pos - 2) == 'n' && *(vt_esl_pos - 3) == 'o' && vt_esl_readPrecedingKeyword1(vt_esl_pos - 4, 'c');
    case 'g':
      if (*(vt_esl_pos - 1) != 'n' || *(vt_esl_pos - 2) != 'i' || *(vt_esl_pos - 3) != 's' || !vt_esl_readPrecedingKeyword1(vt_esl_pos - 4, 'u'))
        return false;
      vt_esl_pos -= 5;
      while (vt_esl_pos > vt_esl_source && vt_esl_isBrOrWs(*vt_esl_pos))
        vt_esl_pos--;
      return *vt_esl_pos == 't' && vt_esl_readPrecedingKeywordn(vt_esl_pos - 1, vt_esl_AWAI, 4);
  }
  return false;
}
static bool vt_esl_isSpread (vt_esl_char16_t* c) {
  return *c == '.' && *(c - 1) == '.' && *(c - 2) == '.';
}
static bool vt_esl_isQuote (vt_esl_char16_t ch) {
  return ch == '\'' || ch == '"';
}
static bool vt_esl_keywordStart (vt_esl_char16_t* vt_esl_pos) {
  return vt_esl_pos == vt_esl_source || vt_esl_isBrOrWsOrPunctuatorOrSpreadNotDot(vt_esl_pos - 1);
}
static bool vt_esl_readPrecedingKeyword1 (vt_esl_char16_t* vt_esl_pos, vt_esl_char16_t c1) {
  if (vt_esl_pos < vt_esl_source) return false;
  return *vt_esl_pos == c1 && (vt_esl_pos == vt_esl_source || vt_esl_isBrOrWsOrPunctuatorNotDot(*(vt_esl_pos - 1)));
}
static bool vt_esl_readPrecedingKeywordn (vt_esl_char16_t* vt_esl_pos, const vt_esl_char16_t* compare, size_t n) {
  if (vt_esl_pos - n + 1 < vt_esl_source) return false;
  return memcmp(vt_esl_pos - n + 1, compare, n * 2) == 0 && (vt_esl_pos - n + 1 == vt_esl_source || vt_esl_isBrOrWsOrPunctuatorOrSpreadNotDot(vt_esl_pos - n));
}
// Detects one of case, debugger, delete, do, else, in, instanceof, new,

//   return, throw, typeof, void, yield ,await

static bool vt_esl_isExpressionKeyword (vt_esl_char16_t* vt_esl_pos) {
  switch (*vt_esl_pos) {
    case 'd':
      switch (*(vt_esl_pos - 1)) {
        case 'i':
          // void
          return vt_esl_readPrecedingKeywordn(vt_esl_pos - 2, vt_esl_VO, 2);
        case 'l':
          // yield
          return vt_esl_readPrecedingKeywordn(vt_esl_pos - 2, vt_esl_YIE, 3);
        default:
          return false;
      }
    case 'e':
      switch (*(vt_esl_pos - 1)) {
        case 's':
          switch (*(vt_esl_pos - 2)) {
            case 'l':
              // else
              return vt_esl_readPrecedingKeyword1(vt_esl_pos - 3, 'e');
            case 'a':
              // case
              return vt_esl_readPrecedingKeyword1(vt_esl_pos - 3, 'c');
            default:
              return false;
          }
        case 't':
          // delete
          return vt_esl_readPrecedingKeywordn(vt_esl_pos - 2, vt_esl_DELE, 4);
        case 'u':
          // continue
          return vt_esl_readPrecedingKeywordn(vt_esl_pos - 2, vt_esl_CONTIN, 6);
        default:
          return false;
      }
    case 'f':
      if (*(vt_esl_pos - 1) != 'o' || *(vt_esl_pos - 2) != 'e')
        return false;
      switch (*(vt_esl_pos - 3)) {
        case 'c':
          // instanceof
          return vt_esl_readPrecedingKeywordn(vt_esl_pos - 4, vt_esl_INSTAN, 6);
        case 'p':
          // typeof
          return vt_esl_readPrecedingKeywordn(vt_esl_pos - 4, vt_esl_TY, 2);
        default:
          return false;
      }
    case 'k':
      // break
      return vt_esl_readPrecedingKeywordn(vt_esl_pos - 1, vt_esl_BREA, 4);
    case 'n':
      // in, return
      return vt_esl_readPrecedingKeyword1(vt_esl_pos - 1, 'i') || vt_esl_readPrecedingKeywordn(vt_esl_pos - 1, vt_esl_RETUR, 5);
    case 'o':
      // do
      return vt_esl_readPrecedingKeyword1(vt_esl_pos - 1, 'd');
    case 'r':
      // debugger
      return vt_esl_readPrecedingKeywordn(vt_esl_pos - 1, vt_esl_DEBUGGE, 7);
    case 't':
      // await
      return vt_esl_readPrecedingKeywordn(vt_esl_pos - 1, vt_esl_AWAI, 4);
    case 'w':
      switch (*(vt_esl_pos - 1)) {
        case 'e':
          // new
          return vt_esl_readPrecedingKeyword1(vt_esl_pos - 2, 'n');
        case 'o':
          // throw
          return vt_esl_readPrecedingKeywordn(vt_esl_pos - 2, vt_esl_THR, 3);
        default:
          return false;
      }
  }
  return false;
}
static bool vt_esl_isParenKeyword (vt_esl_char16_t* curPos) {
  return vt_esl_readPrecedingKeywordn(curPos, vt_esl_WHILE, 5) ||
      vt_esl_readPrecedingKeywordn(curPos, vt_esl_FOR, 3) ||
      vt_esl_readPrecedingKeywordn(curPos, vt_esl_IF, 2);
}
static bool vt_esl_isPunctuator (vt_esl_char16_t ch) {
  // 23 possible punctuator endings: !%&()*+,-./:;<=>?[]^{}|~
  return ch == '!' || ch == '%' || ch == '&' ||
    ch > 39 && ch < 48 || ch > 57 && ch < 64 ||
    ch == '[' || ch == ']' || ch == '^' ||
    ch > 122 && ch < 127;
}
static bool vt_esl_isExpressionPunctuator (vt_esl_char16_t ch) {
  // 20 possible expression endings: !%&(*+,-.:;<=>?[^{|~
  return ch == '!' || ch == '%' || ch == '&' ||
    ch > 39 && ch < 47 && ch != 41 || ch > 57 && ch < 64 ||
    ch == '[' || ch == '^' || ch > 122 && ch < 127 && ch != '}';
}
static bool vt_esl_isBreakOrContinue (vt_esl_char16_t* curPos) {
  switch (*curPos) {
    case 'k':
      return vt_esl_readPrecedingKeywordn(curPos - 1, vt_esl_BREA, 4);
    case 'e':
      if (*(curPos - 1) == 'u')
        return vt_esl_readPrecedingKeywordn(curPos - 2, vt_esl_CONTIN, 6);
  }
  return false;
}
static bool vt_esl_isExpressionTerminator (vt_esl_char16_t* curPos) {
  // detects:
  // => ; ) finally catch else class X
  // as all of these followed by a { will indicate a statement brace
  switch (*curPos) {
    case '>':
      return *(curPos - 1) == '=';
    case ';':
    case ')':
      return true;
    case 'h':
      return vt_esl_readPrecedingKeywordn(curPos - 1, vt_esl_CATC, 4);
    case 'y':
      return vt_esl_readPrecedingKeywordn(curPos - 1, vt_esl_FINALL, 6);
    case 'e':
      return vt_esl_readPrecedingKeywordn(curPos - 1, vt_esl_ELS, 3);
  }
  return false;
}
static void vt_esl_bail (uint32_t error) {
  vt_esl_has_error = true;
  vt_esl_parse_error = error;
  vt_esl_pos = vt_esl_end + 1;
}
static void vt_esl_syntaxError () {
  vt_esl_has_error = true;
  vt_esl_parse_error = vt_esl_pos - vt_esl_source;
  vt_esl_pos = vt_esl_end + 1;
}
#undef vt_esl_TYPE_ONLY_EXPORT
#undef vt_esl_OPEN_TOKEN_STACK_SIZE
#undef vt_esl_DYNAMIC_IMPORT_STACK_SIZE
#undef vt_esl_XPORT
#undef vt_esl_PORT
#undef vt_esl_LASS
#undef vt_esl_ROM
#undef vt_esl_ETA
#undef vt_esl_VO
#undef vt_esl_YIE
#undef vt_esl_DELE
#undef vt_esl_INSTAN
#undef vt_esl_TY
#undef vt_esl_RETUR
#undef vt_esl_DEBUGGE
#undef vt_esl_AWAI
#undef vt_esl_THR
#undef vt_esl_WHILE
#undef vt_esl_FOR
#undef vt_esl_IF
#undef vt_esl_CATC
#undef vt_esl_FINALL
#undef vt_esl_ELS
#undef vt_esl_BREA
#undef vt_esl_CONTIN
#undef vt_esl_SYNC
#undef vt_esl_UNCTION
#undef vt_esl_OURCE
#undef vt_esl_EFER
#undef vt_esl_STATEMENT_END
#undef vt_esl_YPE
#undef vt_esl_NTERFACE
#undef vt_esl_NEW
#undef vt_esl_KEYOF
#undef vt_esl_INFER
#undef vt_esl_TYPEOF
#undef vt_esl_UNIQUE
#undef vt_esl_IMPORT
#undef vt_esl_READONLY
#undef vt_esl_ABSTRACT
#undef vt_esl_THEN
#undef vt_esl_CATCH_KW
#undef vt_esl_FINALLY_KW
#undef vt_esl_ECLARE
#undef vt_esl_XTENDS
#undef vt_esl_NUM
#undef vt_esl_AMESPACE
#undef vt_esl_ONST
#undef vt_esl_ODULE
#undef vt_esl_EQUIRE
#undef vt_esl_LOBAL
#undef vt_esl_SATISFIES
#undef vt_esl_TS_EXPORT_BINDING_INITIALIZER

#endif
