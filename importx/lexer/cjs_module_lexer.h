// cjs-module-lexer 2.3.0, changed by tools/vendor_module_lexers.mjs: do not edit. Its license:
//
// MIT License
// -----------
//
// Copyright (C) 2018-2020 Guy Bedford
//
// Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
#ifndef VESLINT_CJS_MODULE_LEXER_H
#define VESLINT_CJS_MODULE_LEXER_H

#include <stdint.h>

#include <stdbool.h>

#include <stddef.h>

#include <limits.h>

#include <string.h>

static _Thread_local uint32_t vt_cjsl_parse_error;
struct vt_cjsl_Slice {
  const uint16_t* start;
  const uint16_t* vt_cjsl_end;
  struct vt_cjsl_Slice* next;
};
typedef struct vt_cjsl_Slice vt_cjsl_Slice;
struct vt_cjsl_StarExportBinding {
  const uint16_t* specifier_start;
  const uint16_t* specifier_end;
  const uint16_t* id_start;
  const uint16_t* id_end;
};
typedef struct vt_cjsl_StarExportBinding vt_cjsl_StarExportBinding;
static _Thread_local vt_cjsl_Slice* vt_cjsl_first_export = NULL;
static _Thread_local vt_cjsl_Slice* vt_cjsl_export_read_head = NULL;
static _Thread_local vt_cjsl_Slice* vt_cjsl_export_write_head = NULL;
static _Thread_local vt_cjsl_Slice* vt_cjsl_first_reexport = NULL;
static _Thread_local vt_cjsl_Slice* vt_cjsl_reexport_read_head = NULL;
static _Thread_local vt_cjsl_Slice* vt_cjsl_reexport_write_head = NULL;
static _Thread_local vt_cjsl_Slice* vt_cjsl_first_unsafe_getter = NULL;
static _Thread_local vt_cjsl_Slice* vt_cjsl_unsafe_getter_read_head = NULL;
static _Thread_local vt_cjsl_Slice* vt_cjsl_unsafe_getter_write_head = NULL;
static _Thread_local void* vt_cjsl_analysis_base;
static _Thread_local void* vt_cjsl_analysis_head;
static void vt_cjsl_bail (uint32_t err);
static _Thread_local void (*vt_cjsl_addExport)(const uint16_t*, const uint16_t*);
static _Thread_local void (*vt_cjsl_addReexport)(const uint16_t*, const uint16_t*);
static _Thread_local void (*vt_cjsl_addUnsafeGetter)(const uint16_t*, const uint16_t*);
static _Thread_local void (*vt_cjsl_clearReexports)();
static uint32_t vt_cjsl_parseCJS (uint16_t* vt_cjsl_source, uint32_t vt_cjsl_sourceLen, void (*vt_cjsl_addExport)(const uint16_t* start, const uint16_t* vt_cjsl_end), void (*vt_cjsl_addReexport)(const uint16_t* start, const uint16_t* vt_cjsl_end), void (*vt_cjsl_addUnsafeGetter)(const uint16_t*, const uint16_t*), void (*vt_cjsl_clearReexports)());
enum vt_cjsl_RequireType {
  vt_cjsl_Import,
  vt_cjsl_ExportAssign,
  vt_cjsl_ExportStar
};
static void vt_cjsl_tryBacktrackAddStarExportBinding (uint16_t* vt_cjsl_pos);
static bool vt_cjsl_tryParseRequire (enum vt_cjsl_RequireType requireType);
static void vt_cjsl_tryParseLiteralExports ();
static bool vt_cjsl_readExportsOrModuleDotExports (uint16_t ch);
static void vt_cjsl_tryParseModuleExportsDotAssign ();
static void vt_cjsl_tryParseExportsDotAssign (bool assign);
static void vt_cjsl_tryParseObjectDefineOrKeys (bool keys);
static bool vt_cjsl_identifier (uint16_t ch);
static void vt_cjsl_throwIfImportStatement ();
static void vt_cjsl_throwIfExportStatement ();
static void vt_cjsl_readImportString (const uint16_t* ss, uint16_t ch);
static uint16_t vt_cjsl_readExportAs (uint16_t* startPos, uint16_t* endPos);
static uint16_t vt_cjsl_commentWhitespace ();
static void vt_cjsl_stringLiteral (uint16_t quote);
static void vt_cjsl_regularExpression ();
static void vt_cjsl_templateString ();
static void vt_cjsl_blockComment ();
static void vt_cjsl_lineComment ();
static uint16_t vt_cjsl_readToWsOrPunctuator (uint16_t ch);
static uint32_t vt_cjsl_fullCharCode (uint16_t ch);
static uint32_t vt_cjsl_fullCharCodeAtLast (uint16_t* vt_cjsl_pos);
static bool vt_cjsl_isIdentifierStart (uint32_t code);
static bool vt_cjsl_isIdentifierChar (uint32_t code);
static int vt_cjsl_charCodeByteLen (uint32_t ch);
static bool vt_cjsl_isBr (uint16_t c);
static bool vt_cjsl_isBrOrWs (uint16_t c);
static bool vt_cjsl_isBrOrWsOrPunctuator (uint16_t c);
static bool vt_cjsl_isBrOrWsOrPunctuatorNotDot (uint16_t c);
static bool vt_cjsl_str_eq2 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2);
static bool vt_cjsl_str_eq3 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3);
static bool vt_cjsl_str_eq4 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4);
static bool vt_cjsl_str_eq5 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5);
static bool vt_cjsl_str_eq6 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6);
static bool vt_cjsl_str_eq7 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7);
static bool vt_cjsl_str_eq8 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7, uint16_t c8);
static bool vt_cjsl_str_eq9 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7, uint16_t c8, uint16_t c9);
static bool vt_cjsl_str_eq10 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7, uint16_t c8, uint16_t c9, uint16_t c10);
static bool vt_cjsl_str_eq13 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7, uint16_t c8, uint16_t c9, uint16_t c10, uint16_t c11, uint16_t c12, uint16_t c13);
static bool vt_cjsl_str_eq18 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7, uint16_t c8, uint16_t c9, uint16_t c10, uint16_t c11, uint16_t c12, uint16_t c13, uint16_t c14, uint16_t c15, uint16_t c16, uint16_t c17, uint16_t c18);
static bool vt_cjsl_str_eq22 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7, uint16_t c8, uint16_t c9, uint16_t c10, uint16_t c11, uint16_t c12, uint16_t c13, uint16_t c14, uint16_t c15, uint16_t c16, uint16_t c17, uint16_t c18, uint16_t c19, uint16_t c20, uint16_t c21, uint16_t c22);
static bool vt_cjsl_readPrecedingKeyword2(uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2);
static bool vt_cjsl_readPrecedingKeyword3(uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3);
static bool vt_cjsl_readPrecedingKeyword4(uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4);
static bool vt_cjsl_readPrecedingKeyword5(uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5);
static bool vt_cjsl_readPrecedingKeyword6(uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6);
static bool vt_cjsl_readPrecedingKeyword7(uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7);
static bool vt_cjsl_keywordStart (uint16_t* vt_cjsl_pos);
static bool vt_cjsl_isExpressionKeyword (uint16_t* vt_cjsl_pos);
static bool vt_cjsl_isParenKeyword (uint16_t* vt_cjsl_pos);
static bool vt_cjsl_isPunctuator (uint16_t charCode);
static bool vt_cjsl_isExpressionPunctuator (uint16_t charCode);
static bool vt_cjsl_isExpressionTerminator (uint16_t* vt_cjsl_pos);
static void vt_cjsl_nextChar (uint16_t ch);
static void vt_cjsl_nextCharSurrogate (uint16_t ch);
static uint16_t vt_cjsl_readChar ();
static void vt_cjsl_syntaxError (uint32_t code);
static const uint16_t* vt_cjsl_STANDARD_IMPORT = (uint16_t*)0x1;
static const uint16_t* vt_cjsl_IMPORT_META = (uint16_t*)0x2;
static const uint16_t vt_cjsl___empty_char = '\0';
static const uint16_t* vt_cjsl_EMPTY_CHAR = &vt_cjsl___empty_char;
// tracked depth of template and brackets

#define vt_cjsl_STACK_DEPTH 2048

// tracked number of star exports

#define vt_cjsl_MAX_STAR_EXPORTS 256

static _Thread_local const uint16_t* vt_cjsl_source;
static _Thread_local bool vt_cjsl_lastSlashWasDivision;
static _Thread_local uint16_t vt_cjsl_templateStackDepth;
static _Thread_local uint16_t vt_cjsl_openTokenDepth;
static _Thread_local uint16_t vt_cjsl_templateDepth;
static _Thread_local uint16_t vt_cjsl_braceDepth;
static _Thread_local uint16_t* vt_cjsl_lastTokenPos;
static _Thread_local uint16_t* vt_cjsl_pos;
static _Thread_local uint16_t* vt_cjsl_end;
static _Thread_local uint16_t* vt_cjsl_templateStack;
static _Thread_local uint16_t** vt_cjsl_openTokenPosStack;
static _Thread_local vt_cjsl_StarExportBinding* vt_cjsl_starExportStack;
static _Thread_local bool vt_cjsl_nextBraceIsClass;
static _Thread_local uint16_t* vt_cjsl_lastReexportStart;
static _Thread_local uint16_t* vt_cjsl_lastReexportEnd;
// Memory Structure:

// -> source

// -> analysis starts after source

static _Thread_local uint32_t vt_cjsl_error = 0;
static _Thread_local uint32_t vt_cjsl_sourceLen;
static _Thread_local uint16_t vt_cjsl_templateStack_[vt_cjsl_STACK_DEPTH];
static _Thread_local uint16_t* vt_cjsl_openTokenPosStack_[vt_cjsl_STACK_DEPTH];
static _Thread_local bool vt_cjsl_openClassPosStack[vt_cjsl_STACK_DEPTH];
static _Thread_local vt_cjsl_StarExportBinding vt_cjsl_starExportStack_[vt_cjsl_MAX_STAR_EXPORTS];
#define vt_cjsl_STAR_EXPORT_STACK_END (&vt_cjsl_starExportStack_[vt_cjsl_MAX_STAR_EXPORTS - 1])

static inline __attribute__((always_inline)) bool vt_cjsl_isTokenRunChar (uint16_t ch) {
  return (uint16_t)((ch | 32) - 'a') < 26 || (uint16_t)(ch - '0') < 10 ||
    ch == '$' || ch == '_' || ch == '\\' || (ch > 127 && ch != 160);
}
static inline __attribute__((always_inline)) bool vt_cjsl_pushOpenToken (uint16_t* tokenPos) {
  if (vt_cjsl_openTokenDepth == vt_cjsl_STACK_DEPTH) {
    vt_cjsl_syntaxError(12);
    return false;
  }
  vt_cjsl_openTokenPosStack[vt_cjsl_openTokenDepth++] = tokenPos;
  return true;
}
static inline __attribute__((always_inline)) bool vt_cjsl_pushTemplate () {
  if (vt_cjsl_templateStackDepth == vt_cjsl_STACK_DEPTH || vt_cjsl_openTokenDepth == vt_cjsl_STACK_DEPTH) {
    vt_cjsl_syntaxError(12);
    return false;
  }
  vt_cjsl_templateStack[vt_cjsl_templateStackDepth++] = vt_cjsl_templateDepth;
  vt_cjsl_templateDepth = ++vt_cjsl_openTokenDepth;
  return true;
}
// Note: parsing is based on the _assumption_ that the source is already valid

static uint32_t vt_cjsl_parseCJS (uint16_t* _source, uint32_t _sourceLen, void (*_addExport)(const uint16_t*, const uint16_t*), void (*_addReexport)(const uint16_t*, const uint16_t*), void (*_addUnsafeGetter)(const uint16_t*, const uint16_t*), void (*_clearReexports)()) {
  vt_cjsl_source = _source;
  vt_cjsl_sourceLen = _sourceLen;
  if (_addExport)
    vt_cjsl_addExport = _addExport;
  if (_addReexport)
    vt_cjsl_addReexport = _addReexport;
  if (_addUnsafeGetter)
    vt_cjsl_addUnsafeGetter = _addUnsafeGetter;

  vt_cjsl_templateStackDepth = 0;
  vt_cjsl_openTokenDepth = 0;
  vt_cjsl_templateDepth = UINT16_MAX;
  vt_cjsl_lastTokenPos = (uint16_t*)vt_cjsl_EMPTY_CHAR;
  vt_cjsl_lastSlashWasDivision = false;
  vt_cjsl_parse_error = 0;
  vt_cjsl_error = 0;
  vt_cjsl_templateStack = &vt_cjsl_templateStack_[0];
  vt_cjsl_openTokenPosStack = &vt_cjsl_openTokenPosStack_[0];
  vt_cjsl_starExportStack = &vt_cjsl_starExportStack_[0];
  vt_cjsl_nextBraceIsClass = false;

  vt_cjsl_pos = (uint16_t*)(vt_cjsl_source - 1);
  uint16_t ch = '\0';
  vt_cjsl_end = vt_cjsl_pos + vt_cjsl_sourceLen;

  // Handle #!
  if (*vt_cjsl_source == '#' && *(vt_cjsl_source + 1) == '!') {
    if (vt_cjsl_sourceLen == 2)
      return 0;
    vt_cjsl_pos += 2;
    while (vt_cjsl_pos++ < vt_cjsl_end) {
      ch = *vt_cjsl_pos;
      if (ch == '\n' || ch == '\r')
        break;
    }
  }

  while (vt_cjsl_pos++ < vt_cjsl_end) {
    ch = *vt_cjsl_pos;

    if (ch == 32 || ch < 14 && ch > 8)
      continue;

    if (vt_cjsl_openTokenDepth == 0) {
      switch (ch) {
        case 'i':
          if (vt_cjsl_str_eq5(vt_cjsl_pos + 1, 'm', 'p', 'o', 'r', 't') && vt_cjsl_keywordStart(vt_cjsl_pos))
            vt_cjsl_throwIfImportStatement();
          goto skipTokenRun;
        case 'r': {
          uint16_t* startPos = vt_cjsl_pos;
          if (vt_cjsl_tryParseRequire(vt_cjsl_Import) && vt_cjsl_keywordStart(startPos))
            vt_cjsl_tryBacktrackAddStarExportBinding(startPos - 1);
          goto skipTokenRun;
        }
        case '_':
          if (vt_cjsl_str_eq22(vt_cjsl_pos + 1, 'i', 'n', 't', 'e', 'r', 'o', 'p', 'R', 'e', 'q', 'u', 'i', 'r', 'e', 'W', 'i', 'l', 'd', 'c', 'a', 'r', 'd') && (vt_cjsl_keywordStart(vt_cjsl_pos) || *(vt_cjsl_pos - 1) == '.')) {
            uint16_t* startPos = vt_cjsl_pos;
            vt_cjsl_pos += 23;
            if (*vt_cjsl_pos == '(') {
              vt_cjsl_pos++;
              if (!vt_cjsl_pushOpenToken(vt_cjsl_lastTokenPos))
                return vt_cjsl_error;
              if (vt_cjsl_tryParseRequire(vt_cjsl_Import) && vt_cjsl_keywordStart(startPos))
                vt_cjsl_tryBacktrackAddStarExportBinding(startPos - 1);
            }
          }
          else if (vt_cjsl_str_eq7(vt_cjsl_pos + 1, '_', 'e', 'x', 'p', 'o', 'r', 't') && (vt_cjsl_keywordStart(vt_cjsl_pos) || *(vt_cjsl_pos - 1) == '.')) {
            vt_cjsl_pos += 8;
            if (vt_cjsl_str_eq4(vt_cjsl_pos, 'S', 't', 'a', 'r'))
              vt_cjsl_pos += 4;
            if (*vt_cjsl_pos == '(') {
              if (!vt_cjsl_pushOpenToken(vt_cjsl_lastTokenPos))
                return vt_cjsl_error;
              if (*(vt_cjsl_pos + 1) == 'r') {
                vt_cjsl_pos++;
                vt_cjsl_tryParseRequire(vt_cjsl_ExportStar);
              }
            }
          }
          goto skipTokenRun;
      }
    }

    switch (ch) {
      case 'e':
        if (vt_cjsl_str_eq5(vt_cjsl_pos + 1, 'x', 'p', 'o', 'r', 't') && vt_cjsl_keywordStart(vt_cjsl_pos)) {
          if (*(vt_cjsl_pos + 6) == 's')
            vt_cjsl_tryParseExportsDotAssign(false);
          else if (vt_cjsl_openTokenDepth == 0)
            vt_cjsl_throwIfExportStatement();
        }
        goto skipTokenRun;
      case 'c':
        if (vt_cjsl_keywordStart(vt_cjsl_pos) && vt_cjsl_str_eq4(vt_cjsl_pos + 1, 'l', 'a', 's', 's') && vt_cjsl_isBrOrWs(*(vt_cjsl_pos + 5)))
          vt_cjsl_nextBraceIsClass = true;
        goto skipTokenRun;
      case 'm':
        if (vt_cjsl_str_eq5(vt_cjsl_pos + 1, 'o', 'd', 'u', 'l', 'e') && vt_cjsl_keywordStart(vt_cjsl_pos))
          vt_cjsl_tryParseModuleExportsDotAssign();
        goto skipTokenRun;
      case 'O':
        if (vt_cjsl_str_eq5(vt_cjsl_pos + 1, 'b', 'j', 'e', 'c', 't') && vt_cjsl_keywordStart(vt_cjsl_pos))
          vt_cjsl_tryParseObjectDefineOrKeys(vt_cjsl_openTokenDepth == 0);
        goto skipTokenRun;
      case '(':
        if (!vt_cjsl_pushOpenToken(vt_cjsl_lastTokenPos))
          return vt_cjsl_error;
        break;
      case ')':
        if (vt_cjsl_openTokenDepth == 0)
          return vt_cjsl_syntaxError(8), vt_cjsl_error;
        vt_cjsl_openTokenDepth--;
        break;
      case '{':
        if (!vt_cjsl_pushOpenToken(vt_cjsl_lastTokenPos))
          return vt_cjsl_error;
        vt_cjsl_openClassPosStack[vt_cjsl_openTokenDepth - 1] = vt_cjsl_nextBraceIsClass;
        vt_cjsl_nextBraceIsClass = false;
        break;
      case '}':
        if (vt_cjsl_openTokenDepth == 0)
          return vt_cjsl_syntaxError(2), false;
        if (vt_cjsl_openTokenDepth-- == vt_cjsl_templateDepth) {
          vt_cjsl_templateDepth = vt_cjsl_templateStack[--vt_cjsl_templateStackDepth];
          vt_cjsl_templateString();
        }
        else {
          if (vt_cjsl_templateDepth != UINT16_MAX && vt_cjsl_openTokenDepth < vt_cjsl_templateDepth)
            return vt_cjsl_syntaxError(3), vt_cjsl_error;
        }
        break;
      case '<':
        // TODO: <!-- XML comment support
        break;
      case '\'':
      case '"':
        vt_cjsl_stringLiteral(ch);
        break;
      case '/': {
        uint16_t next_ch = *(vt_cjsl_pos + 1);
        if (next_ch == '/') {
          vt_cjsl_lineComment();
          // dont update lastToken
          continue;
        }
        else if (next_ch == '*') {
          vt_cjsl_blockComment();
          // dont update lastToken
          continue;
        }
        else {
          // Division / regex ambiguity handling based on checking backtrack analysis of:
          // - what token came previously (lastToken)
          // - if a closing brace or paren, what token came before the corresponding
          //   opening brace or paren (lastOpenTokenIndex)
          uint16_t lastToken = *vt_cjsl_lastTokenPos;
          if (vt_cjsl_isExpressionPunctuator(lastToken) &&
              !(lastToken == '.' && (*(vt_cjsl_lastTokenPos - 1) >= '0' && *(vt_cjsl_lastTokenPos - 1) <= '9')) &&
              !(lastToken == '+' && *(vt_cjsl_lastTokenPos - 1) == '+') && !(lastToken == '-' && *(vt_cjsl_lastTokenPos - 1) == '-') ||
              lastToken == ')' && vt_cjsl_isParenKeyword(vt_cjsl_openTokenPosStack[vt_cjsl_openTokenDepth]) ||
              lastToken == '}' && (vt_cjsl_isExpressionTerminator(vt_cjsl_openTokenPosStack[vt_cjsl_openTokenDepth]) || vt_cjsl_openClassPosStack[vt_cjsl_openTokenDepth]) ||
              lastToken == '/' && vt_cjsl_lastSlashWasDivision ||
              vt_cjsl_isExpressionKeyword(vt_cjsl_lastTokenPos) ||
              !lastToken) {
            vt_cjsl_regularExpression();
            vt_cjsl_lastSlashWasDivision = false;
          }
          else {
            vt_cjsl_lastSlashWasDivision = true;
          }
        }
        break;
      }
      case '`':
        if (vt_cjsl_templateDepth == UINT16_MAX - 1)
          return vt_cjsl_syntaxError(4), vt_cjsl_error;
        vt_cjsl_templateString();
        break;
      default:
      skipTokenRun:
        if (!vt_cjsl_isTokenRunChar(*vt_cjsl_pos))
          break;
        while (vt_cjsl_isTokenRunChar(*(vt_cjsl_pos + 1)))
          vt_cjsl_pos++;
    }
    vt_cjsl_lastTokenPos = vt_cjsl_pos;
  }

  if (vt_cjsl_templateDepth != UINT16_MAX || vt_cjsl_openTokenDepth || vt_cjsl_error)
    return vt_cjsl_error;

  // success
  return 0;
}
static void vt_cjsl_tryBacktrackAddStarExportBinding (uint16_t* bPos) {
  while (*bPos == ' ' && bPos > vt_cjsl_source)
    bPos--;
  if (*bPos == '=') {
    bPos--;
    while (*bPos == ' ' && bPos > vt_cjsl_source)
      bPos--;
    uint32_t charCode;
    uint16_t* id_end = bPos;
    bool identifierStart = false;
    while ((charCode = vt_cjsl_fullCharCodeAtLast(bPos)) && bPos > vt_cjsl_source) {
      if (charCode == '\\')
        return;
      if (!vt_cjsl_isIdentifierChar(charCode))
        break;
      identifierStart = vt_cjsl_isIdentifierStart(charCode);
      bPos -= vt_cjsl_charCodeByteLen(charCode);
    }
    if (identifierStart && *bPos == ' ') {
      // gracefully overflow if there are too many star export bindings to track
      if (vt_cjsl_starExportStack == vt_cjsl_STAR_EXPORT_STACK_END)
        return;
      vt_cjsl_starExportStack->id_start = bPos + 1;
      vt_cjsl_starExportStack->id_end = id_end + 1;
      while (*bPos == ' ' && bPos > vt_cjsl_source)
        bPos--;
      switch (*bPos) {
        case 'r':
          if (!vt_cjsl_readPrecedingKeyword2(bPos - 1, 'v', 'a'))
            return;
          break;
        case 't':
          if (!vt_cjsl_readPrecedingKeyword2(bPos - 1, 'l', 'e') && !vt_cjsl_readPrecedingKeyword4(bPos - 1, 'c', 'o', 'n', 's'))
            return;
          break;
        default: return;
      }
      vt_cjsl_starExportStack++;
    }
  }
}
static bool vt_cjsl_tryParseObjectHasOwnProperty (uint16_t* it_id_start, ptrdiff_t it_id_len) {
  uint16_t ch = vt_cjsl_commentWhitespace();
  if (ch != 'O' || !vt_cjsl_str_eq5(vt_cjsl_pos + 1, 'b', 'j', 'e', 'c', 't')) return false;
  vt_cjsl_pos += 6;
  ch = vt_cjsl_commentWhitespace();
  if (ch != '.') return false;
  vt_cjsl_pos++;
  ch = vt_cjsl_commentWhitespace();
  if (ch == 'p') {
    if (!vt_cjsl_str_eq8(vt_cjsl_pos + 1, 'r', 'o', 't', 'o', 't', 'y', 'p', 'e')) return false;
    vt_cjsl_pos += 9;
    ch = vt_cjsl_commentWhitespace();
    if (ch != '.') return false;
    vt_cjsl_pos++;
    ch = vt_cjsl_commentWhitespace();
  }
  if (ch != 'h' || !vt_cjsl_str_eq13(vt_cjsl_pos + 1, 'a', 's', 'O', 'w', 'n', 'P', 'r', 'o', 'p', 'e', 'r', 't', 'y')) return false;
  vt_cjsl_pos += 14;
  ch = vt_cjsl_commentWhitespace();
  if (ch != '.') return false;
  vt_cjsl_pos++;
  ch = vt_cjsl_commentWhitespace();
  if (ch != 'c' || !vt_cjsl_str_eq3(vt_cjsl_pos + 1, 'a', 'l', 'l')) return false;
  vt_cjsl_pos += 4;
  ch = vt_cjsl_commentWhitespace();
  if (ch != '(') return false;
  vt_cjsl_pos++;
  ch = vt_cjsl_commentWhitespace();
  if (!vt_cjsl_identifier(ch)) return false;
  ch = vt_cjsl_commentWhitespace();
  if (ch != ',') return false;
  vt_cjsl_pos++;
  ch = vt_cjsl_commentWhitespace();
  if (memcmp(vt_cjsl_pos, it_id_start, it_id_len * sizeof(uint16_t)) != 0) return false;
  vt_cjsl_pos += it_id_len;
  ch = vt_cjsl_commentWhitespace();
  if (ch != ')') return false;
  vt_cjsl_pos++;
  return true;
}
static void vt_cjsl_tryParseObjectDefineOrKeys (bool keys) {
  vt_cjsl_pos += 6;
  uint16_t* revertPos = vt_cjsl_pos - 1;
  uint16_t ch = vt_cjsl_commentWhitespace();
  if (ch == '.') {
    vt_cjsl_pos++;
    ch = vt_cjsl_commentWhitespace();
    if (ch == 'd' && vt_cjsl_str_eq13(vt_cjsl_pos + 1, 'e', 'f', 'i', 'n', 'e', 'P', 'r', 'o', 'p', 'e', 'r', 't', 'y')) {
      uint16_t* exportStart = 0;
      uint16_t* exportEnd = 0;
      while (true) {
        vt_cjsl_pos += 14;
        revertPos = vt_cjsl_pos - 1;
        ch = vt_cjsl_commentWhitespace();
        if (ch != '(') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        if (!vt_cjsl_readExportsOrModuleDotExports(ch)) break;
        ch = vt_cjsl_commentWhitespace();
        if (ch != ',') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        if (ch != '\'' && ch != '"') break;
        exportStart = vt_cjsl_pos;
        vt_cjsl_stringLiteral(ch);
        exportEnd = ++vt_cjsl_pos;
        ch = vt_cjsl_commentWhitespace();
        if (ch != ',') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        if (ch != '{') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        if (ch == 'e') {
          if (!vt_cjsl_str_eq9(vt_cjsl_pos + 1, 'n', 'u', 'm', 'e', 'r', 'a', 'b', 'l', 'e')) break;
          vt_cjsl_pos += 10;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ':') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != 't' || !vt_cjsl_str_eq3(vt_cjsl_pos + 1, 'r', 'u', 'e')) break;
          vt_cjsl_pos += 4;
          ch = vt_cjsl_commentWhitespace();
          if (ch != 44) break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
        }
        if (ch == 'v') {
          if (!vt_cjsl_str_eq4(vt_cjsl_pos + 1, 'a', 'l', 'u', 'e')) break;
          vt_cjsl_pos += 5;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ':') break;
          vt_cjsl_addExport(exportStart, exportEnd);
          vt_cjsl_pos = revertPos;
          return;
        }
        else if (ch == 'g') {
          if (!vt_cjsl_str_eq2(vt_cjsl_pos + 1, 'e', 't')) break;
          vt_cjsl_pos += 3;
          ch = vt_cjsl_commentWhitespace();
          if (ch == ':') {
            vt_cjsl_pos++;
            ch = vt_cjsl_commentWhitespace();
            if (ch != 'f') break;
            if (!vt_cjsl_str_eq7(vt_cjsl_pos + 1, 'u', 'n', 'c', 't', 'i', 'o', 'n')) break;
            vt_cjsl_pos += 8;
            uint16_t* lastPos = vt_cjsl_pos;
            ch = vt_cjsl_commentWhitespace();
            if (ch != '(' && (lastPos == vt_cjsl_pos || !vt_cjsl_identifier(ch))) break;
            ch = vt_cjsl_commentWhitespace();
          }
          if (ch != '(') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ')') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '{') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != 'r') break;
          if (!vt_cjsl_str_eq5(vt_cjsl_pos + 1, 'e', 't', 'u', 'r', 'n')) break;
          vt_cjsl_pos += 6;
          ch = vt_cjsl_commentWhitespace();
          if (!vt_cjsl_identifier(ch)) break;
          ch = vt_cjsl_commentWhitespace();
          if (ch == '.') {
            vt_cjsl_pos++;
            ch = vt_cjsl_commentWhitespace();
            if (!vt_cjsl_identifier(ch)) break;
            ch = vt_cjsl_commentWhitespace();
          }
          else if (ch == '[') {
            vt_cjsl_pos++;
            ch = vt_cjsl_commentWhitespace();
            if (ch == '\'' || ch == '"') vt_cjsl_stringLiteral(ch);
            else break;
            vt_cjsl_pos++;
            ch = vt_cjsl_commentWhitespace();
            if (ch != ']') break;
            vt_cjsl_pos++;
            ch = vt_cjsl_commentWhitespace();
          }
          if (ch == ';') {
            vt_cjsl_pos++;
            ch = vt_cjsl_commentWhitespace();
          }
          if (ch != '}') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch == ',') {
            vt_cjsl_pos++;
            ch = vt_cjsl_commentWhitespace();
          }
          if (ch != '}') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ')') break;
          vt_cjsl_addExport(exportStart, exportEnd);
          return;
        }
        break;
      }
      if (exportEnd > 0) {
        vt_cjsl_addUnsafeGetter(exportStart, exportEnd);
      }
    }
    else if (keys && ch == 'k' && vt_cjsl_str_eq3(vt_cjsl_pos + 1, 'e', 'y', 's')) {
      while (true) {
        vt_cjsl_pos += 4;
        revertPos = vt_cjsl_pos - 1;
        ch = vt_cjsl_commentWhitespace();
        if (ch != '(') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        uint16_t* id_start = vt_cjsl_pos;
        if (!vt_cjsl_identifier(ch)) break;
        ptrdiff_t id_len = vt_cjsl_pos - id_start;
        ch = vt_cjsl_commentWhitespace();
        if (ch != ')') break;

        revertPos = vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        if (ch != '.') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        if (ch != 'f' || !vt_cjsl_str_eq6(vt_cjsl_pos + 1, 'o', 'r', 'E', 'a', 'c', 'h')) break;
        vt_cjsl_pos += 7;
        ch = vt_cjsl_commentWhitespace();
        revertPos = vt_cjsl_pos - 1;
        if (ch != '(') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        if (ch != 'f' || !vt_cjsl_str_eq7(vt_cjsl_pos + 1, 'u', 'n', 'c', 't', 'i', 'o', 'n')) break;
        vt_cjsl_pos += 8;
        ch = vt_cjsl_commentWhitespace();
        if (ch != '(') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        uint16_t* it_id_start = vt_cjsl_pos;
        if (!vt_cjsl_identifier(ch)) break;
        ptrdiff_t it_id_len = vt_cjsl_pos - it_id_start;
        ch = vt_cjsl_commentWhitespace();
        if (ch != ')') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        if (ch != '{') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        if (ch != 'i' || *(vt_cjsl_pos + 1) != 'f') break;
        vt_cjsl_pos += 2;
        ch = vt_cjsl_commentWhitespace();
        if (ch != '(') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        if (memcmp(vt_cjsl_pos, it_id_start, it_id_len * sizeof(uint16_t)) != 0) break;
        vt_cjsl_pos += it_id_len;
        ch = vt_cjsl_commentWhitespace();
        // `if (` IDENTIFIER$2 `===` ( `'default'` | `"default"` ) `||` IDENTIFIER$2 `===` ( '__esModule' | `"__esModule"` ) `) return` `;`? |
        if (ch == '=') {
          if (!vt_cjsl_str_eq2(vt_cjsl_pos + 1, '=', '=')) break;
          vt_cjsl_pos += 3;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '"' && ch != '\'') break;
          uint16_t quot = ch;
          if (!vt_cjsl_str_eq7(vt_cjsl_pos + 1, 'd', 'e', 'f', 'a', 'u', 'l', 't')) break;
          vt_cjsl_pos += 8;
          ch = vt_cjsl_commentWhitespace();
          if (ch != quot) break;
          vt_cjsl_pos += 1;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '|' || *(vt_cjsl_pos + 1) != '|') break;
          vt_cjsl_pos += 2;
          ch = vt_cjsl_commentWhitespace();
          if (memcmp(vt_cjsl_pos, it_id_start, it_id_len * sizeof(uint16_t)) != 0) break;
          vt_cjsl_pos += it_id_len;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '=' || !vt_cjsl_str_eq2(vt_cjsl_pos + 1, '=', '=')) break;
          vt_cjsl_pos += 3;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '"' && ch != '\'') break;
          quot = ch;
          if (!vt_cjsl_str_eq10(vt_cjsl_pos + 1, '_', '_', 'e', 's', 'M', 'o', 'd', 'u', 'l', 'e')) break;
          vt_cjsl_pos += 11;
          ch = vt_cjsl_commentWhitespace();
          if (ch != quot) break;
          vt_cjsl_pos += 1;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ')') break;
          vt_cjsl_pos += 1;
          ch = vt_cjsl_commentWhitespace();
          if (ch != 'r' || !vt_cjsl_str_eq5(vt_cjsl_pos + 1, 'e', 't', 'u', 'r', 'n')) break;
          vt_cjsl_pos += 6;
          ch = vt_cjsl_commentWhitespace();
          if (ch == ';')
            vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();

          // `if (`
          if (ch == 'i' && *(vt_cjsl_pos + 1) == 'f') {
            bool inIf = true;
            vt_cjsl_pos += 2;
            ch = vt_cjsl_commentWhitespace();
            if (ch != '(') break;
            vt_cjsl_pos++;
            uint16_t *ifInnerPos = vt_cjsl_pos;

            // `Object.prototype.hasOwnProperty.call(`  IDENTIFIER `, ` IDENTIFIER$2 `)) return` `;`?
            if (vt_cjsl_tryParseObjectHasOwnProperty(it_id_start, it_id_len)) {
              ch = vt_cjsl_commentWhitespace();
              if (ch != ')') break;
              vt_cjsl_pos++;
              ch = vt_cjsl_commentWhitespace();
              if (ch != 'r' || !vt_cjsl_str_eq5(vt_cjsl_pos + 1, 'e', 't', 'u', 'r', 'n')) break;
              vt_cjsl_pos += 6;
              ch = vt_cjsl_commentWhitespace();
              if (ch == ';')
                vt_cjsl_pos++;
              ch = vt_cjsl_commentWhitespace();
              // match next if
              if (ch == 'i' && *(vt_cjsl_pos + 1) == 'f') {
                vt_cjsl_pos += 2;
                ch = vt_cjsl_commentWhitespace();
                if (ch != '(') break;
                vt_cjsl_pos++;
              }
              else {
                inIf = false;
              }
            }
            else {
              vt_cjsl_pos = ifInnerPos;
            }

            // `if (` IDENTIFIER$2 `in` EXPORTS_IDENTIFIER `&&` EXPORTS_IDENTIFIER `[` IDENTIFIER$2 `] ===` IDENTIFIER$1 `[` IDENTIFIER$2 `]) return` `;`?
            if (inIf) {
              if (memcmp(vt_cjsl_pos, it_id_start, it_id_len * sizeof(uint16_t)) != 0) break;
              vt_cjsl_pos += it_id_len;
              ch = vt_cjsl_commentWhitespace();
              if (ch != 'i' || !vt_cjsl_str_eq2(vt_cjsl_pos + 1, 'n', ' ')) break;
              vt_cjsl_pos += 3;
              ch = vt_cjsl_commentWhitespace();
              if (!vt_cjsl_readExportsOrModuleDotExports(ch)) break;
              ch = vt_cjsl_commentWhitespace();
              if (ch != '&' || *(vt_cjsl_pos + 1) != '&') break;
              vt_cjsl_pos += 2;
              ch = vt_cjsl_commentWhitespace();
              if (!vt_cjsl_readExportsOrModuleDotExports(ch)) break;
              ch = vt_cjsl_commentWhitespace();
              if (ch != '[') break;
              vt_cjsl_pos++;
              ch = vt_cjsl_commentWhitespace();
              if (memcmp(vt_cjsl_pos, it_id_start, it_id_len * sizeof(uint16_t)) != 0) break;
              vt_cjsl_pos += it_id_len;
              ch = vt_cjsl_commentWhitespace();
              if (ch != ']') break;
              vt_cjsl_pos++;
              ch = vt_cjsl_commentWhitespace();
              if (ch != '=' || !vt_cjsl_str_eq2(vt_cjsl_pos + 1, '=', '=')) break;
              vt_cjsl_pos += 3;
              ch = vt_cjsl_commentWhitespace();
              if (memcmp(vt_cjsl_pos, id_start, id_len * sizeof(uint16_t)) != 0) break;
              vt_cjsl_pos += id_len;
              ch = vt_cjsl_commentWhitespace();
              if (ch != '[') break;
              vt_cjsl_pos++;
              ch = vt_cjsl_commentWhitespace();
              if (memcmp(vt_cjsl_pos, it_id_start, it_id_len * sizeof(uint16_t)) != 0) break;
              vt_cjsl_pos += it_id_len;
              ch = vt_cjsl_commentWhitespace();
              if (ch != ']') break;
              vt_cjsl_pos++;
              ch = vt_cjsl_commentWhitespace();
              if (ch != ')') break;
              vt_cjsl_pos++;
              ch = vt_cjsl_commentWhitespace();
              if (ch != 'r' || !vt_cjsl_str_eq5(vt_cjsl_pos + 1, 'e', 't', 'u', 'r', 'n')) break;
              vt_cjsl_pos += 6;
              ch = vt_cjsl_commentWhitespace();
              if (ch == ';')
                vt_cjsl_pos++;
              ch = vt_cjsl_commentWhitespace();
            }
          }
        }
        // `if (` IDENTIFIER$2 `!==` ( `'default'` | `"default"` ) (`&& !` IDENTIFIER `.hasOwnProperty(` IDENTIFIER$2 `)`  )? `)`
        else if (ch == '!') {
          if (!vt_cjsl_str_eq2(vt_cjsl_pos + 1, '=', '=')) break;
          vt_cjsl_pos += 3;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '"' && ch != '\'') break;
          uint16_t quot = ch;
          if (!vt_cjsl_str_eq7(vt_cjsl_pos + 1, 'd', 'e', 'f', 'a', 'u', 'l', 't')) break;
          vt_cjsl_pos += 8;
          ch = vt_cjsl_commentWhitespace();
          if (ch != quot) break;
          vt_cjsl_pos += 1;
          ch = vt_cjsl_commentWhitespace();
          if (ch == '&') {
            if (*(vt_cjsl_pos + 1) != '&') break;
            vt_cjsl_pos += 2;
            ch = vt_cjsl_commentWhitespace();
            if (ch != '!') break;
            vt_cjsl_pos += 1;
            ch = vt_cjsl_commentWhitespace();
            if (ch == 'O' && vt_cjsl_str_eq6(vt_cjsl_pos + 1, 'b', 'j', 'e', 'c', 't', '.')) {
              if (!vt_cjsl_tryParseObjectHasOwnProperty(it_id_start, it_id_len)) break;
            }
            else if (vt_cjsl_identifier(ch)) {
              ch = vt_cjsl_commentWhitespace();
              if (ch != '.') break;
              vt_cjsl_pos++;
              ch = vt_cjsl_commentWhitespace();
              if (ch != 'h' || !vt_cjsl_str_eq13(vt_cjsl_pos + 1, 'a', 's', 'O', 'w', 'n', 'P', 'r', 'o', 'p', 'e', 'r', 't', 'y')) break;
              vt_cjsl_pos += 14;
              ch = vt_cjsl_commentWhitespace();
              if (ch != '(') break;
              vt_cjsl_pos += 1;
              ch = vt_cjsl_commentWhitespace();
              if (memcmp(vt_cjsl_pos, it_id_start, it_id_len * sizeof(uint16_t)) != 0) break;
              vt_cjsl_pos += it_id_len;
              ch = vt_cjsl_commentWhitespace();
              if (ch != ')') break;
              vt_cjsl_pos += 1;
            }
            ch = vt_cjsl_commentWhitespace();
          }
          if (ch != ')') break;
          vt_cjsl_pos += 1;
          ch = vt_cjsl_commentWhitespace();
        }
        else break;

        // EXPORTS_IDENTIFIER `[` IDENTIFIER$2 `] =` IDENTIFIER$1 `[` IDENTIFIER$2 `]`
        if (vt_cjsl_readExportsOrModuleDotExports(ch)) {
          ch = vt_cjsl_commentWhitespace();
          if (ch != '[') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (memcmp(vt_cjsl_pos, it_id_start, it_id_len * sizeof(uint16_t)) != 0) break;
          vt_cjsl_pos += it_id_len;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ']') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '=') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (memcmp(vt_cjsl_pos, id_start, id_len * sizeof(uint16_t)) != 0) break;
          vt_cjsl_pos += id_len;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '[') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (memcmp(vt_cjsl_pos, it_id_start, it_id_len * sizeof(uint16_t)) != 0) break;
          vt_cjsl_pos += it_id_len;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ']') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch == ';') {
            vt_cjsl_pos++;
            ch = vt_cjsl_commentWhitespace();
          }
        }
        // `Object.defineProperty(` EXPORTS_IDENTIFIER `, ` IDENTIFIER$2 `, { enumerable: true, get: function () { return ` IDENTIFIER$1 `[` IDENTIFIER$2 `]; } })`
        else if (ch == 'O') {
          if (!vt_cjsl_str_eq5(vt_cjsl_pos + 1, 'b', 'j', 'e', 'c', 't')) break;
          vt_cjsl_pos += 6;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '.') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != 'd' || !vt_cjsl_str_eq13(vt_cjsl_pos + 1, 'e', 'f', 'i', 'n', 'e', 'P', 'r', 'o', 'p', 'e', 'r', 't', 'y')) break;
          vt_cjsl_pos += 14;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '(') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (!vt_cjsl_readExportsOrModuleDotExports(ch)) break;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ',') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (memcmp(vt_cjsl_pos, it_id_start, it_id_len * sizeof(uint16_t)) != 0) break;
          vt_cjsl_pos += it_id_len;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ',') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '{') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != 'e' || !vt_cjsl_str_eq9(vt_cjsl_pos + 1, 'n', 'u', 'm', 'e', 'r', 'a', 'b', 'l', 'e')) break;
          vt_cjsl_pos += 10;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ':') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != 't' && !vt_cjsl_str_eq3(vt_cjsl_pos + 1, 'r', 'u', 'e')) break;
          vt_cjsl_pos += 4;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ',') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != 'g' || !vt_cjsl_str_eq2(vt_cjsl_pos + 1, 'e', 't')) break;
          vt_cjsl_pos += 3;
          ch = vt_cjsl_commentWhitespace();
          if (ch == ':') {
            vt_cjsl_pos++;
            ch = vt_cjsl_commentWhitespace();
            if (ch != 'f') break;
            if (!vt_cjsl_str_eq7(vt_cjsl_pos + 1, 'u', 'n', 'c', 't', 'i', 'o', 'n')) break;
            vt_cjsl_pos += 8;
            uint16_t* lastPos = vt_cjsl_pos;
            ch = vt_cjsl_commentWhitespace();
            if (ch != '(' && (lastPos == vt_cjsl_pos || !vt_cjsl_identifier(ch))) break;
            ch = vt_cjsl_commentWhitespace();
          }
          if (ch != '(') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ')') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '{') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != 'r' || !vt_cjsl_str_eq5(vt_cjsl_pos + 1, 'e', 't', 'u', 'r', 'n')) break;
          vt_cjsl_pos += 6;
          ch = vt_cjsl_commentWhitespace();
          if (memcmp(vt_cjsl_pos, id_start, id_len * sizeof(uint16_t)) != 0) break;
          vt_cjsl_pos += id_len;
          ch = vt_cjsl_commentWhitespace();
          if (ch != '[') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (memcmp(vt_cjsl_pos, it_id_start, it_id_len * sizeof(uint16_t)) != 0) break;
          vt_cjsl_pos += it_id_len;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ']') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch == ';') {
            vt_cjsl_pos++;
            ch = vt_cjsl_commentWhitespace();
          }
          if (ch != '}') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch == ',') {
            vt_cjsl_pos++;
            ch = vt_cjsl_commentWhitespace();
          }
          if (ch != '}') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch != ')') break;
          vt_cjsl_pos++;
          ch = vt_cjsl_commentWhitespace();
          if (ch == ';') {
            vt_cjsl_pos++;
            ch = vt_cjsl_commentWhitespace();
          }
        }
        else break;

        if (ch != '}') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        if (ch != ')') break;

        // search through export bindings to see if this is a star export
        // this is done last because it is a linear search through all require bindings
        // and by doing this search last after verifying the structure match,
        // we don't have to worry about the slow search algorithm
        vt_cjsl_StarExportBinding* curCheckBinding = &vt_cjsl_starExportStack_[0];
        while (curCheckBinding != vt_cjsl_starExportStack) {
          if (id_len == curCheckBinding->id_end - curCheckBinding->id_start &&
              0 == memcmp(id_start, curCheckBinding->id_start, id_len * sizeof(uint16_t))) {
            vt_cjsl_addReexport(curCheckBinding->specifier_start, curCheckBinding->specifier_end);
            vt_cjsl_pos = revertPos;
            return;
          }
          curCheckBinding++;
        }
        return;
      }
    }
  }
  vt_cjsl_pos = revertPos;
}
static bool vt_cjsl_readExportsOrModuleDotExports (uint16_t ch) {
  uint16_t* revertPos = vt_cjsl_pos;
  if (ch == 'm' && vt_cjsl_str_eq5(vt_cjsl_pos + 1, 'o', 'd', 'u', 'l', 'e')) {
    vt_cjsl_pos += 6;
    ch = vt_cjsl_commentWhitespace();
    if (ch != '.') {
      vt_cjsl_pos = revertPos;
      return false;
    }
    vt_cjsl_pos++;
    ch = vt_cjsl_commentWhitespace();
  }
  if (ch == 'e' && vt_cjsl_str_eq6(vt_cjsl_pos + 1, 'x', 'p', 'o', 'r', 't', 's')) {
    vt_cjsl_pos += 7;
    return true;
  }
  else {
    vt_cjsl_pos = revertPos;
    return false;
  }
}
static void vt_cjsl_tryParseModuleExportsDotAssign () {
  vt_cjsl_pos += 6;
  uint16_t* revertPos = vt_cjsl_pos - 1;
  uint16_t ch = vt_cjsl_commentWhitespace();
  if (ch == '.') {
    vt_cjsl_pos++;
    ch = vt_cjsl_commentWhitespace();
    if (ch == 'e' && vt_cjsl_str_eq6(vt_cjsl_pos + 1, 'x', 'p', 'o', 'r', 't', 's')) {
      vt_cjsl_tryParseExportsDotAssign(true);
      return;
    }
  }
  vt_cjsl_pos = revertPos;
}
static void vt_cjsl_tryParseExportsDotAssign (bool assign) {
  vt_cjsl_pos += 7;
  uint16_t* revertPos = vt_cjsl_pos - 1;
  uint16_t ch = vt_cjsl_commentWhitespace();
  switch (ch) {
    // exports.asdf
    case '.': {
      vt_cjsl_pos++;
      ch = vt_cjsl_commentWhitespace();
      uint16_t* startPos = vt_cjsl_pos;
      if (vt_cjsl_identifier(ch)) {
        uint16_t* endPos = vt_cjsl_pos;
        ch = vt_cjsl_commentWhitespace();
        if (ch == '=') {
          vt_cjsl_addExport(startPos, endPos);
          return;
        }
      }
      break;
    }
    // exports['asdf']
    case '[': {
      vt_cjsl_pos++;
      ch = vt_cjsl_commentWhitespace();
      if (ch == '\'' || ch == '"') {
        uint16_t* startPos = vt_cjsl_pos;
        vt_cjsl_stringLiteral(ch);
        uint16_t* endPos = ++vt_cjsl_pos;
        ch = vt_cjsl_commentWhitespace();
        if (ch != ']') break;
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        if (ch != '=') break;
        vt_cjsl_addExport(startPos, endPos);
      }
      break;
    }
    // module.exports =
    case '=': {
      if (assign) {
        vt_cjsl_clearReexports();
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        // { ... }
        if (ch == '{') {
          vt_cjsl_tryParseLiteralExports();
          return;
        }

        // require('...')
        if (ch == 'r')
          vt_cjsl_tryParseRequire(vt_cjsl_ExportAssign);
      }
    }
  }
  vt_cjsl_pos = revertPos;
}
static bool vt_cjsl_tryParseRequire (enum vt_cjsl_RequireType requireType) {
  uint16_t* revertPos = vt_cjsl_pos;
  // require('...')
  if (vt_cjsl_str_eq6(vt_cjsl_pos + 1, 'e', 'q', 'u', 'i', 'r', 'e')) {
    vt_cjsl_pos += 7;
    uint16_t ch = vt_cjsl_commentWhitespace();
    if (ch == '(') {
      vt_cjsl_pos++;
      ch = vt_cjsl_commentWhitespace();
      uint16_t* reexportStart = vt_cjsl_pos;
      if (ch == '\'' || ch == '"') {
        vt_cjsl_stringLiteral(ch);
        uint16_t* reexportEnd = ++vt_cjsl_pos;
        ch = vt_cjsl_commentWhitespace();
        if (ch == ')') {
          switch (requireType) {
            case vt_cjsl_ExportStar:
              vt_cjsl_addReexport(reexportStart, reexportEnd);
              return true;
            case vt_cjsl_ExportAssign:
              vt_cjsl_addReexport(reexportStart, reexportEnd);
              return true;
            default:
              vt_cjsl_starExportStack->specifier_start = reexportStart;
              vt_cjsl_starExportStack->specifier_end = reexportEnd;
              return true;
          }
        }
      }
    }
    vt_cjsl_pos = revertPos;
  }
  return false;
}
static void vt_cjsl_tryParseLiteralExports () {
  uint16_t* revertPos = vt_cjsl_pos - 1;
  while (vt_cjsl_pos++ < vt_cjsl_end) {
    uint16_t ch = vt_cjsl_commentWhitespace();
    uint16_t* startPos = vt_cjsl_pos;
    if (vt_cjsl_identifier(ch)) {
      uint16_t* endPos = vt_cjsl_pos;
      ch = vt_cjsl_commentWhitespace();
      if (ch == ':') {
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        // nothing more complex than identifier expressions for now
        if (!vt_cjsl_identifier(ch)) {
          vt_cjsl_pos = revertPos;
          return;
        }
        ch = *vt_cjsl_pos;
      }
      vt_cjsl_addExport(startPos, endPos);
    }
    else if (ch == '\'' || ch == '"') {
      uint16_t* startPos = vt_cjsl_pos;
      vt_cjsl_stringLiteral(ch);
      uint16_t* endPos = ++vt_cjsl_pos;
      ch = vt_cjsl_commentWhitespace();
      if (ch == ':') {
        vt_cjsl_pos++;
        ch = vt_cjsl_commentWhitespace();
        // nothing more complex than identifier expressions for now
        if (!vt_cjsl_identifier(ch)) {
          vt_cjsl_pos = revertPos;
          return;
        }
        ch = *vt_cjsl_pos;
        vt_cjsl_addExport(startPos, endPos);
      }
    }
    else if (ch == '.' && vt_cjsl_str_eq2(vt_cjsl_pos + 1, '.', '.')) {
      vt_cjsl_pos += 3;
      if (*vt_cjsl_pos == 'r' && vt_cjsl_tryParseRequire(vt_cjsl_ExportAssign)) {
        vt_cjsl_pos++;
      }
      else if (!vt_cjsl_identifier(*vt_cjsl_pos)) {
        vt_cjsl_pos = revertPos;
        return;
      }
      ch = vt_cjsl_commentWhitespace();
    }
    else {
      vt_cjsl_pos = revertPos;
      return;
    }

    if (ch == '}')
      return;

    if (ch != ',') {
      vt_cjsl_pos = revertPos;
      return;
    }
  }
}
// Identifier detection, ported from Acorn

// ## Character categories

// Big ugly regular expressions that match characters in the

// whitespace, identifier, and identifier-start categories. These

// are only applied when a character is found to actually have a

// code point above 128.

// Generated by `bin/generate-identifier-regex.js`.

static bool vt_cjsl_isNonASCIIidentifierStartChar (uint32_t ch) {
  return ch == 0xaa || ch == 0xb5 || ch == 0xba || ch >= 0xc0 && ch <= 0xd6 || ch >= 0xd8 && ch <= 0xf6 || ch >= 0xf8 && ch <= 0x02c1 ||
      ch >= 0x02c6 && ch <= 0x02d1 || ch >= 0x02e0 && ch <= 0x02e4 || ch == 0x02ec || ch == 0x02ee || ch >= 0x0370 && ch <= 0x0374 || ch == 0x0376 || ch == 0x0377 || ch >= 0x037a && ch <= 0x037d || ch == 0x037f || ch == 0x0386 || ch >= 0x0388 && ch <= 0x038a || ch == 0x038c || ch >= 0x038e && ch <= 0x03a1 || ch >= 0x03a3 && ch <= 0x03f5 || ch >= 0x03f7 && ch <= 0x0481 || ch >= 0x048a && ch <= 0x052f || ch >= 0x0531 && ch <= 0x0556 || ch == 0x0559 || ch >= 0x0560 && ch <= 0x0588 || ch >= 0x05d0 && ch <= 0x05ea || ch >= 0x05ef && ch <= 0x05f2 || ch >= 0x0620 && ch <= 0x064a || ch == 0x066e || ch == 0x066f || ch >= 0x0671 && ch <= 0x06d3 || ch == 0x06d5 || ch == 0x06e5 || ch == 0x06e6 || ch == 0x06ee || ch == 0x06ef || ch >= 0x06fa && ch <= 0x06fc || ch == 0x06ff || ch == 0x0710 || ch >= 0x0712 && ch <= 0x072f || ch >= 0x074d && ch <= 0x07a5 || ch == 0x07b1 || ch >= 0x07ca && ch <= 0x07ea || ch == 0x07f4 || ch == 0x07f5 || ch == 0x07fa || ch >= 0x0800 && ch <= 0x0815 || ch == 0x081a || ch == 0x0824 || ch == 0x0828 || ch >= 0x0840 && ch <= 0x0858 || ch >= 0x0860 && ch <= 0x086a || ch >= 0x08a0 && ch <= 0x08b4 || ch >= 0x08b6 && ch <= 0x08bd || ch >= 0x0904 && ch <= 0x0939 || ch == 0x093d || ch == 0x0950 || ch >= 0x0958 && ch <= 0x0961 || ch >= 0x0971 && ch <= 0x0980 || ch >= 0x0985 && ch <= 0x098c || ch == 0x098f || ch == 0x0990 || ch >= 0x0993 && ch <= 0x09a8 || ch >= 0x09aa && ch <= 0x09b0 || ch == 0x09b2 || ch >= 0x09b6 && ch <= 0x09b9 || ch == 0x09bd || ch == 0x09ce || ch == 0x09dc || ch == 0x09dd || ch >= 0x09df && ch <= 0x09e1 || ch == 0x09f0 || ch == 0x09f1 || ch == 0x09fc || ch >= 0x0a05 && ch <= 0x0a0a || ch == 0x0a0f || ch == 0x0a10 || ch >= 0x0a13 && ch <= 0x0a28 || ch >= 0x0a2a && ch <= 0x0a30 || ch == 0x0a32 || ch == 0x0a33 || ch == 0x0a35 || ch == 0x0a36 || ch == 0x0a38 || ch == 0x0a39 || ch >= 0x0a59 && ch <= 0x0a5c || ch == 0x0a5e || ch >= 0x0a72 && ch <= 0x0a74 || ch >= 0x0a85 && ch <= 0x0a8d || ch >= 0x0a8f && ch <= 0x0a91 || ch >= 0x0a93 && ch <= 0x0aa8 || ch >= 0x0aaa && ch <= 0x0ab0 || ch == 0x0ab2 || ch == 0x0ab3 || ch >= 0x0ab5 && ch <= 0x0ab9 || ch == 0x0abd || ch == 0x0ad0 || ch == 0x0ae0 || ch == 0x0ae1 || ch == 0x0af9 || ch >= 0x0b05 && ch <= 0x0b0c || ch == 0x0b0f || ch == 0x0b10 || ch >= 0x0b13 && ch <= 0x0b28 || ch >= 0x0b2a && ch <= 0x0b30 || ch == 0x0b32 || ch == 0x0b33 || ch >= 0x0b35 && ch <= 0x0b39 || ch == 0x0b3d || ch == 0x0b5c || ch == 0x0b5d || ch >= 0x0b5f && ch <= 0x0b61 || ch == 0x0b71 || ch == 0x0b83 || ch >= 0x0b85 && ch <= 0x0b8a || ch >= 0x0b8e && ch <= 0x0b90 || ch >= 0x0b92 && ch <= 0x0b95 || ch == 0x0b99 || ch == 0x0b9a || ch == 0x0b9c || ch == 0x0b9e || ch == 0x0b9f || ch == 0x0ba3 || ch == 0x0ba4 || ch >= 0x0ba8 && ch <= 0x0baa || ch >= 0x0bae && ch <= 0x0bb9 || ch == 0x0bd0 || ch >= 0x0c05 && ch <= 0x0c0c || ch >= 0x0c0e && ch <= 0x0c10 || ch >= 0x0c12 && ch <= 0x0c28 || ch >= 0x0c2a && ch <= 0x0c39 || ch == 0x0c3d || ch >= 0x0c58 && ch <= 0x0c5a || ch == 0x0c60 || ch == 0x0c61 || ch == 0x0c80 || ch >= 0x0c85 && ch <= 0x0c8c || ch >= 0x0c8e && ch <= 0x0c90 || ch >= 0x0c92 && ch <= 0x0ca8 || ch >= 0x0caa && ch <= 0x0cb3 || ch >= 0x0cb5 && ch <= 0x0cb9 || ch == 0x0cbd || ch == 0x0cde || ch == 0x0ce0 || ch == 0x0ce1 || ch == 0x0cf1 || ch == 0x0cf2 || ch >= 0x0d05 && ch <= 0x0d0c || ch >= 0x0d0e && ch <= 0x0d10 || ch >= 0x0d12 && ch <= 0x0d3a || ch == 0x0d3d || ch == 0x0d4e || ch >= 0x0d54 && ch <= 0x0d56 || ch >= 0x0d5f && ch <= 0x0d61 || ch >= 0x0d7a && ch <= 0x0d7f || ch >= 0x0d85 && ch <= 0x0d96 || ch >= 0x0d9a && ch <= 0x0db1 || ch >= 0x0db3 && ch <= 0x0dbb || ch == 0x0dbd || ch >= 0x0dc0 && ch <= 0x0dc6 || ch >= 0x0e01 && ch <= 0x0e30 || ch == 0x0e32 || ch == 0x0e33 || ch >= 0x0e40 && ch <= 0x0e46 || ch == 0x0e81 || ch == 0x0e82 || ch == 0x0e84 || ch == 0x0e87 || ch == 0x0e88 || ch == 0x0e8a || ch == 0x0e8d || ch >= 0x0e94 && ch <= 0x0e97 || ch >= 0x0e99 && ch <= 0x0e9f || ch >= 0x0ea1 && ch <= 0x0ea3 || ch == 0x0ea5 || ch == 0x0ea7 || ch == 0x0eaa || ch == 0x0eab || ch >= 0x0ead && ch <= 0x0eb0 || ch == 0x0eb2 || ch == 0x0eb3 || ch == 0x0ebd || ch >= 0x0ec0 && ch <= 0x0ec4 || ch == 0x0ec6 || ch >= 0x0edc && ch <= 0x0edf || ch == 0x0f00 || ch >= 0x0f40 && ch <= 0x0f47 || ch >= 0x0f49 && ch <= 0x0f6c || ch >= 0x0f88 && ch <= 0x0f8c || ch >= 0x1000 && ch <= 0x102a || ch == 0x103f || ch >= 0x1050 && ch <= 0x1055 || ch >= 0x105a && ch <= 0x105d || ch == 0x1061 || ch == 0x1065 || ch == 0x1066 || ch >= 0x106e && ch <= 0x1070 || ch >= 0x1075 && ch <= 0x1081 || ch == 0x108e || ch >= 0x10a0 && ch <= 0x10c5 || ch == 0x10c7 || ch == 0x10cd || ch >= 0x10d0 && ch <= 0x10fa || ch >= 0x10fc && ch <= 0x1248 || ch >= 0x124a && ch <= 0x124d || ch >= 0x1250 && ch <= 0x1256 || ch == 0x1258 || ch >= 0x125a && ch <= 0x125d || ch >= 0x1260 && ch <= 0x1288 || ch >= 0x128a && ch <= 0x128d || ch >= 0x1290 && ch <= 0x12b0 || ch >= 0x12b2 && ch <= 0x12b5 || ch >= 0x12b8 && ch <= 0x12be || ch == 0x12c0 || ch >= 0x12c2 && ch <= 0x12c5 || ch >= 0x12c8 && ch <= 0x12d6 || ch >= 0x12d8 && ch <= 0x1310 || ch >= 0x1312 && ch <= 0x1315 || ch >= 0x1318 && ch <= 0x135a || ch >= 0x1380 && ch <= 0x138f || ch >= 0x13a0 && ch <= 0x13f5 || ch >= 0x13f8 && ch <= 0x13fd || ch >= 0x1401 && ch <= 0x166c || ch >= 0x166f && ch <= 0x167f || ch >= 0x1681 && ch <= 0x169a || ch >= 0x16a0 && ch <= 0x16ea || ch >= 0x16ee && ch <= 0x16f8 || ch >= 0x1700 && ch <= 0x170c || ch >= 0x170e && ch <= 0x1711 || ch >= 0x1720 && ch <= 0x1731 || ch >= 0x1740 && ch <= 0x1751 || ch >= 0x1760 && ch <= 0x176c || ch >= 0x176e && ch <= 0x1770 || ch >= 0x1780 && ch <= 0x17b3 || ch == 0x17d7 || ch == 0x17dc || ch >= 0x1820 && ch <= 0x1878 || ch >= 0x1880 && ch <= 0x18a8 || ch == 0x18aa || ch >= 0x18b0 && ch <= 0x18f5 || ch >= 0x1900 && ch <= 0x191e || ch >= 0x1950 && ch <= 0x196d || ch >= 0x1970 && ch <= 0x1974 || ch >= 0x1980 && ch <= 0x19ab || ch >= 0x19b0 && ch <= 0x19c9 || ch >= 0x1a00 && ch <= 0x1a16 || ch >= 0x1a20 && ch <= 0x1a54 || ch == 0x1aa7 || ch >= 0x1b05 && ch <= 0x1b33 || ch >= 0x1b45 && ch <= 0x1b4b || ch >= 0x1b83 && ch <= 0x1ba0 || ch == 0x1bae || ch == 0x1baf || ch >= 0x1bba && ch <= 0x1be5 || ch >= 0x1c00 && ch <= 0x1c23 || ch >= 0x1c4d && ch <= 0x1c4f || ch >= 0x1c5a && ch <= 0x1c7d || ch >= 0x1c80 && ch <= 0x1c88 || ch >= 0x1c90 && ch <= 0x1cba || ch >= 0x1cbd && ch <= 0x1cbf || ch >= 0x1ce9 && ch <= 0x1cec || ch >= 0x1cee && ch <= 0x1cf1 || ch == 0x1cf5 || ch == 0x1cf6 || ch >= 0x1d00 && ch <= 0x1dbf || ch >= 0x1e00 && ch <= 0x1f15 || ch >= 0x1f18 && ch <= 0x1f1d || ch >= 0x1f20 && ch <= 0x1f45 || ch >= 0x1f48 && ch <= 0x1f4d || ch >= 0x1f50 && ch <= 0x1f57 || ch == 0x1f59 || ch == 0x1f5b || ch == 0x1f5d || ch >= 0x1f5f && ch <= 0x1f7d || ch >= 0x1f80 && ch <= 0x1fb4 || ch >= 0x1fb6 && ch <= 0x1fbc || ch == 0x1fbe || ch >= 0x1fc2 && ch <= 0x1fc4 || ch >= 0x1fc6 && ch <= 0x1fcc || ch >= 0x1fd0 && ch <= 0x1fd3 || ch >= 0x1fd6 && ch <= 0x1fdb || ch >= 0x1fe0 && ch <= 0x1fec || ch >= 0x1ff2 && ch <= 0x1ff4 || ch >= 0x1ff6 && ch <= 0x1ffc || ch == 0x2071 || ch == 0x207f || ch >= 0x2090 && ch <= 0x209c || ch == 0x2102 || ch == 0x2107 || ch >= 0x210a && ch <= 0x2113 || ch == 0x2115 || ch >= 0x2118 && ch <= 0x211d || ch == 0x2124 || ch == 0x2126 || ch == 0x2128 || ch >= 0x212a && ch <= 0x2139 || ch >= 0x213c && ch <= 0x213f || ch >= 0x2145 && ch <= 0x2149 || ch == 0x214e || ch >= 0x2160 && ch <= 0x2188 || ch >= 0x2c00 && ch <= 0x2c2e || ch >= 0x2c30 && ch <= 0x2c5e || ch >= 0x2c60 && ch <= 0x2ce4 || ch >= 0x2ceb && ch <= 0x2cee || ch == 0x2cf2 || ch == 0x2cf3 || ch >= 0x2d00 && ch <= 0x2d25 || ch == 0x2d27 || ch == 0x2d2d || ch >= 0x2d30 && ch <= 0x2d67 || ch == 0x2d6f || ch >= 0x2d80 && ch <= 0x2d96 || ch >= 0x2da0 && ch <= 0x2da6 || ch >= 0x2da8 && ch <= 0x2dae || ch >= 0x2db0 && ch <= 0x2db6 || ch >= 0x2db8 && ch <= 0x2dbe || ch >= 0x2dc0 && ch <= 0x2dc6 || ch >= 0x2dc8 && ch <= 0x2dce || ch >= 0x2dd0 && ch <= 0x2dd6 || ch >= 0x2dd8 && ch <= 0x2dde || ch >= 0x3005 && ch <= 0x3007 || ch >= 0x3021 && ch <= 0x3029 || ch >= 0x3031 && ch <= 0x3035 || ch >= 0x3038 && ch <= 0x303c || ch >= 0x3041 && ch <= 0x3096 || ch >= 0x309b && ch <= 0x309f || ch >= 0x30a1 && ch <= 0x30fa || ch >= 0x30fc && ch <= 0x30ff || ch >= 0x3105 && ch <= 0x312f || ch >= 0x3131 && ch <= 0x318e || ch >= 0x31a0 && ch <= 0x31ba || ch >= 0x31f0 && ch <= 0x31ff || ch >= 0x3400 && ch <= 0x4db5 || ch >= 0x4e00 && ch <= 0x9fef || ch >= 0xa000 && ch <= 0xa48c || ch >= 0xa4d0 && ch <= 0xa4fd || ch >= 0xa500 && ch <= 0xa60c || ch >= 0xa610 && ch <= 0xa61f || ch == 0xa62a || ch == 0xa62b || ch >= 0xa640 && ch <= 0xa66e || ch >= 0xa67f && ch <= 0xa69d || ch >= 0xa6a0 && ch <= 0xa6ef || ch >= 0xa717 && ch <= 0xa71f || ch >= 0xa722 && ch <= 0xa788 || ch >= 0xa78b && ch <= 0xa7b9 || ch >= 0xa7f7 && ch <= 0xa801 || ch >= 0xa803 && ch <= 0xa805 || ch >= 0xa807 && ch <= 0xa80a || ch >= 0xa80c && ch <= 0xa822 || ch >= 0xa840 && ch <= 0xa873 || ch >= 0xa882 && ch <= 0xa8b3 || ch >= 0xa8f2 && ch <= 0xa8f7 || ch == 0xa8fb || ch == 0xa8fd || ch == 0xa8fe || ch >= 0xa90a && ch <= 0xa925 || ch >= 0xa930 && ch <= 0xa946 || ch >= 0xa960 && ch <= 0xa97c || ch >= 0xa984 && ch <= 0xa9b2 || ch == 0xa9cf || ch >= 0xa9e0 && ch <= 0xa9e4 || ch >= 0xa9e6 && ch <= 0xa9ef || ch >= 0xa9fa && ch <= 0xa9fe || ch >= 0xaa00 && ch <= 0xaa28 || ch >= 0xaa40 && ch <= 0xaa42 || ch >= 0xaa44 && ch <= 0xaa4b || ch >= 0xaa60 && ch <= 0xaa76 || ch == 0xaa7a || ch >= 0xaa7e && ch <= 0xaaaf || ch == 0xaab1 || ch == 0xaab5 || ch == 0xaab6 || ch >= 0xaab9 && ch <= 0xaabd || ch == 0xaac0 || ch == 0xaac2 || ch >= 0xaadb && ch <= 0xaadd || ch >= 0xaae0 && ch <= 0xaaea || ch >= 0xaaf2 && ch <= 0xaaf4 || ch >= 0xab01 && ch <= 0xab06 || ch >= 0xab09 && ch <= 0xab0e || ch >= 0xab11 && ch <= 0xab16 || ch >= 0xab20 && ch <= 0xab26 || ch >= 0xab28 && ch <= 0xab2e ||
      ch >= 0xab30 && ch <= 0xab5a || ch >= 0xab5c && ch <= 0xab65 || ch >= 0xab70 && ch <= 0xabe2 || ch >= 0xac00 && ch <= 0xd7a3 || ch >= 0xd7b0 && ch <= 0xd7c6 || ch >= 0xd7cb && ch <= 0xd7fb || ch >= 0xf900 && ch <= 0xfa6d || ch >= 0xfa70 && ch <= 0xfad9 || ch >= 0xfb00 && ch <= 0xfb06 || ch >= 0xfb13 && ch <= 0xfb17 || ch == 0xfb1d || ch >= 0xfb1f && ch <= 0xfb28 || ch >= 0xfb2a && ch <= 0xfb36 || ch >= 0xfb38 && ch <= 0xfb3c || ch == 0xfb3e || ch == 0xfb40 || ch == 0xfb41 || ch == 0xfb43 || ch == 0xfb44 || ch >= 0xfb46 && ch <= 0xfbb1 || ch >= 0xfbd3 && ch <= 0xfd3d || ch >= 0xfd50 && ch <= 0xfd8f || ch >= 0xfd92 && ch <= 0xfdc7 || ch >= 0xfdf0 && ch <= 0xfdfb || ch >= 0xfe70 && ch <= 0xfe74 || ch >= 0xfe76 && ch <= 0xfefc || ch >= 0xff21 && ch <= 0xff3a || ch >= 0xff41 && ch <= 0xff5a || ch >= 0xff66 && ch <= 0xffbe || ch >= 0xffc2 && ch <= 0xffc7 || ch >= 0xffca && ch <= 0xffcf || ch >= 0xffd2 && ch <= 0xffd7 || ch >= 0xffda && ch <= 0xffdc;
}
static bool vt_cjsl_isNonASCIIidentifierChar (uint32_t ch) {
  return vt_cjsl_isNonASCIIidentifierStartChar(ch) || ch == 0x200c || ch == 0x200d || ch == 0xb7 || ch >= 0x0300 && ch <= 0x036f || ch == 0x0387 || ch >= 0x0483 && ch <= 0x0487 || ch >= 0x0591 && ch <= 0x05bd || ch == 0x05bf || ch == 0x05c1 || ch == 0x05c2 || ch == 0x05c4 || ch == 0x05c5 || ch == 0x05c7 || ch >= 0x0610 && ch <= 0x061a || ch >= 0x064b && ch <= 0x0669 || ch == 0x0670 || ch >= 0x06d6 && ch <= 0x06dc || ch >= 0x06df && ch <= 0x06e4 || ch == 0x06e7 || ch == 0x06e8 || ch >= 0x06ea && ch <= 0x06ed || ch >= 0x06f0 && ch <= 0x06f9 || ch == 0x0711 || ch >= 0x0730 && ch <= 0x074a || ch >= 0x07a6 && ch <= 0x07b0 || ch >= 0x07c0 && ch <= 0x07c9 || ch >= 0x07eb && ch <= 0x07f3 || ch == 0x07fd || ch >= 0x0816 && ch <= 0x0819 || ch >= 0x081b && ch <= 0x0823 || ch >= 0x0825 && ch <= 0x0827 || ch >= 0x0829 && ch <= 0x082d || ch >= 0x0859 && ch <= 0x085b || ch >= 0x08d3 && ch <= 0x08e1 || ch >= 0x08e3 && ch <= 0x0903 || ch >= 0x093a && ch <= 0x093c || ch >= 0x093e && ch <= 0x094f || ch >= 0x0951 && ch <= 0x0957 || ch == 0x0962 || ch == 0x0963 || ch >= 0x0966 && ch <= 0x096f || ch >= 0x0981 && ch <= 0x0983 || ch == 0x09bc || ch >= 0x09be && ch <= 0x09c4 || ch == 0x09c7 || ch == 0x09c8 || ch >= 0x09cb && ch <= 0x09cd || ch == 0x09d7 || ch == 0x09e2 || ch == 0x09e3 || ch >= 0x09e6 && ch <= 0x09ef || ch == 0x09fe || ch >= 0x0a01 && ch <= 0x0a03 || ch == 0x0a3c || ch >= 0x0a3e && ch <= 0x0a42 || ch == 0x0a47 || ch == 0x0a48 || ch >= 0x0a4b && ch <= 0x0a4d || ch == 0x0a51 || ch >= 0x0a66 && ch <= 0x0a71 || ch == 0x0a75 || ch >= 0x0a81 && ch <= 0x0a83 || ch == 0x0abc || ch >= 0x0abe && ch <= 0x0ac5 || ch >= 0x0ac7 && ch <= 0x0ac9 || ch >= 0x0acb && ch <= 0x0acd || ch == 0x0ae2 || ch == 0x0ae3 || ch >= 0x0ae6 && ch <= 0x0aef || ch >= 0x0afa && ch <= 0x0aff || ch >= 0x0b01 && ch <= 0x0b03 || ch == 0x0b3c || ch >= 0x0b3e && ch <= 0x0b44 || ch == 0x0b47 || ch == 0x0b48 || ch >= 0x0b4b && ch <= 0x0b4d || ch == 0x0b56 || ch == 0x0b57 || ch == 0x0b62 || ch == 0x0b63 || ch >= 0x0b66 && ch <= 0x0b6f || ch == 0x0b82 || ch >= 0x0bbe && ch <= 0x0bc2 || ch >= 0x0bc6 && ch <= 0x0bc8 || ch >= 0x0bca && ch <= 0x0bcd || ch == 0x0bd7 || ch >= 0x0be6 && ch <= 0x0bef || ch >= 0x0c00 && ch <= 0x0c04 || ch >= 0x0c3e && ch <= 0x0c44 || ch >= 0x0c46 && ch <= 0x0c48 || ch >= 0x0c4a && ch <= 0x0c4d || ch == 0x0c55 || ch == 0x0c56 || ch == 0x0c62 || ch == 0x0c63 || ch >= 0x0c66 && ch <= 0x0c6f || ch >= 0x0c81 && ch <= 0x0c83 || ch == 0x0cbc || ch >= 0x0cbe && ch <= 0x0cc4 || ch >= 0x0cc6 && ch <= 0x0cc8 || ch >= 0x0cca && ch <= 0x0ccd || ch == 0x0cd5 || ch == 0x0cd6 || ch == 0x0ce2 || ch == 0x0ce3 || ch >= 0x0ce6 && ch <= 0x0cef || ch >= 0x0d00 && ch <= 0x0d03 || ch == 0x0d3b || ch == 0x0d3c || ch >= 0x0d3e && ch <= 0x0d44 || ch >= 0x0d46 && ch <= 0x0d48 || ch >= 0x0d4a && ch <= 0x0d4d || ch == 0x0d57 || ch == 0x0d62 || ch == 0x0d63 || ch >= 0x0d66 && ch <= 0x0d6f || ch == 0x0d82 || ch == 0x0d83 || ch == 0x0dca || ch >= 0x0dcf && ch <= 0x0dd4 || ch == 0x0dd6 || ch >= 0x0dd8 && ch <= 0x0ddf || ch >= 0x0de6 && ch <= 0x0def || ch == 0x0df2 || ch == 0x0df3 || ch == 0x0e31 || ch >= 0x0e34 && ch <= 0x0e3a || ch >= 0x0e47 && ch <= 0x0e4e || ch >= 0x0e50 && ch <= 0x0e59 || ch == 0x0eb1 || ch >= 0x0eb4 && ch <= 0x0eb9 || ch == 0x0ebb || ch == 0x0ebc || ch >= 0x0ec8 && ch <= 0x0ecd || ch >= 0x0ed0 && ch <= 0x0ed9 || ch == 0x0f18 || ch == 0x0f19 || ch >= 0x0f20 && ch <= 0x0f29 || ch == 0x0f35 || ch == 0x0f37 || ch == 0x0f39 || ch == 0x0f3e || ch == 0x0f3f || ch >= 0x0f71 && ch <= 0x0f84 || ch == 0x0f86 || ch == 0x0f87 || ch >= 0x0f8d && ch <= 0x0f97 || ch >= 0x0f99 && ch <= 0x0fbc || ch == 0x0fc6 || ch >= 0x102b && ch <= 0x103e || ch >= 0x1040 && ch <= 0x1049 || ch >= 0x1056 && ch <= 0x1059 || ch >= 0x105e && ch <= 0x1060 || ch >= 0x1062 && ch <= 0x1064 || ch >= 0x1067 && ch <= 0x106d || ch >= 0x1071 && ch <= 0x1074 || ch >= 0x1082 && ch <= 0x108d || ch >= 0x108f && ch <= 0x109d || ch >= 0x135d && ch <= 0x135f || ch >= 0x1369 && ch <= 0x1371 || ch >= 0x1712 && ch <= 0x1714 || ch >= 0x1732 && ch <= 0x1734 || ch == 0x1752 || ch == 0x1753 || ch == 0x1772 || ch == 0x1773 || ch >= 0x17b4 && ch <= 0x17d3 || ch == 0x17dd || ch >= 0x17e0 && ch <= 0x17e9 || ch >= 0x180b && ch <= 0x180d || ch >= 0x1810 && ch <= 0x1819 || ch == 0x18a9 || ch >= 0x1920 && ch <= 0x192b || ch >= 0x1930 && ch <= 0x193b || ch >= 0x1946 && ch <= 0x194f || ch >= 0x19d0 && ch <= 0x19da || ch >= 0x1a17 && ch <= 0x1a1b || ch >= 0x1a55 && ch <= 0x1a5e || ch >= 0x1a60 && ch <= 0x1a7c || ch >= 0x1a7f && ch <= 0x1a89 || ch >= 0x1a90 && ch <= 0x1a99 || ch >= 0x1ab0 && ch <= 0x1abd || ch >= 0x1b00 && ch <= 0x1b04 || ch >= 0x1b34 && ch <= 0x1b44 || ch >= 0x1b50 && ch <= 0x1b59 || ch >= 0x1b6b && ch <= 0x1b73 || ch >= 0x1b80 && ch <= 0x1b82 || ch >= 0x1ba1 && ch <= 0x1bad || ch >= 0x1bb0 && ch <= 0x1bb9 || ch >= 0x1be6 && ch <= 0x1bf3 || ch >= 0x1c24 && ch <= 0x1c37 || ch >= 0x1c40 && ch <= 0x1c49 || ch >= 0x1c50 && ch <= 0x1c59 || ch >= 0x1cd0 && ch <= 0x1cd2 || ch >= 0x1cd4 && ch <= 0x1ce8 || ch == 0x1ced || ch >= 0x1cf2 && ch <= 0x1cf4 || ch >= 0x1cf7 && ch <= 0x1cf9 || ch >= 0x1dc0 && ch <= 0x1df9 || ch >= 0x1dfb && ch <= 0x1dff || ch == 0x203f || ch == 0x2040 || ch == 0x2054 || ch >= 0x20d0 && ch <= 0x20dc || ch == 0x20e1 || ch >= 0x20e5 && ch <= 0x20f0 || ch >= 0x2cef && ch <= 0x2cf1 || ch == 0x2d7f || ch >= 0x2de0 && ch <= 0x2dff || ch >= 0x302a && ch <= 0x302f || ch == 0x3099 || ch == 0x309a || ch >= 0xa620 && ch <= 0xa629 || ch == 0xa66f || ch >= 0xa674 && ch <= 0xa67d || ch == 0xa69e || ch == 0xa69f || ch == 0xa6f0 || ch == 0xa6f1 || ch == 0xa802 || ch == 0xa806 || ch == 0xa80b || ch >= 0xa823 && ch <= 0xa827 || ch == 0xa880 || ch == 0xa881 || ch >= 0xa8b4 && ch <= 0xa8c5 || ch >= 0xa8d0 && ch <= 0xa8d9 || ch >= 0xa8e0 && ch <= 0xa8f1 || ch >= 0xa8ff && ch <= 0xa909 || ch >= 0xa926 && ch <= 0xa92d || ch >= 0xa947 && ch <= 0xa953 || ch >= 0xa980 && ch <= 0xa983 || ch >= 0xa9b3 && ch <= 0xa9c0 || ch >= 0xa9d0 && ch <= 0xa9d9 || ch == 0xa9e5 || ch >= 0xa9f0 && ch <= 0xa9f9 || ch >= 0xaa29 && ch <= 0xaa36 || ch == 0xaa43 || ch == 0xaa4c || ch == 0xaa4d || ch >= 0xaa50 && ch <= 0xaa59 || ch >= 0xaa7b && ch <= 0xaa7d || ch == 0xaab0 || ch >= 0xaab2 && ch <= 0xaab4 || ch == 0xaab7 || ch == 0xaab8 || ch == 0xaabe || ch == 0xaabf || ch == 0xaac1 || ch >= 0xaaeb && ch <= 0xaaef || ch == 0xaaf5 || ch == 0xaaf6 || ch >= 0xabe3 && ch <= 0xabea || ch == 0xabec || ch == 0xabed || ch >= 0xabf0 && ch <= 0xabf9 || ch == 0xfb1e || ch >= 0xfe00 && ch <= 0xfe0f || ch >= 0xfe20 && ch <= 0xfe2f || ch == 0xfe33 || ch == 0xfe34 || ch >= 0xfe4d && ch <= 0xfe4f || ch >= 0xff10 && ch <= 0xff19 || ch == 0xff3f;
}
// These are a run-length and offset encoded representation of the

// >0xffff code points that are a valid part of identifiers. The

// offset starts at 0x10000, and each pair of numbers represents an

// offset to the next range, and then a size of the range. They were

// generated by bin/generate-identifier-regex.js

static uint32_t vt_cjsl_astralIdentifierStartCodes[] = { 0,11,2,25,2,18,2,1,2,14,3,13,35,122,70,52,268,28,4,48,48,31,14,29,6,37,11,29,3,35,5,7,2,4,43,157,19,35,5,35,5,39,9,51,157,310,10,21,11,7,153,5,3,0,2,43,2,1,4,0,3,22,11,22,10,30,66,18,2,1,11,21,11,25,71,55,7,1,65,0,16,3,2,2,2,28,43,28,4,28,36,7,2,27,28,53,11,21,11,18,14,17,111,72,56,50,14,50,14,35,349,41,7,1,79,28,11,0,9,21,107,20,28,22,13,52,76,44,33,24,27,35,30,0,3,0,9,34,4,0,13,47,15,3,22,0,2,0,36,17,2,24,85,6,2,0,2,3,2,14,2,9,8,46,39,7,3,1,3,21,2,6,2,1,2,4,4,0,19,0,13,4,159,52,19,3,21,2,31,47,21,1,2,0,185,46,42,3,37,47,21,0,60,42,14,0,72,26,230,43,117,63,32,7,3,0,3,7,2,1,2,23,16,0,2,0,95,7,3,38,17,0,2,0,29,0,11,39,8,0,22,0,12,45,20,0,35,56,264,8,2,36,18,0,50,29,113,6,2,1,2,37,22,0,26,5,2,1,2,31,15,0,328,18,190,0,80,921,103,110,18,195,2749,1070,4050,582,8634,568,8,30,114,29,19,47,17,3,32,20,6,18,689,63,129,74,6,0,67,12,65,1,2,0,29,6135,9,1237,43,8,8952,286,50,2,18,3,9,395,2309,106,6,12,4,8,8,9,5991,84,2,70,2,1,3,0,3,1,3,3,2,11,2,0,2,6,2,64,2,3,3,7,2,6,2,27,2,3,2,4,2,0,4,6,2,339,3,24,2,24,2,30,2,24,2,30,2,24,2,30,2,24,2,30,2,24,2,7,2357,44,11,6,17,0,370,43,1301,196,60,67,8,0,1205,3,2,26,2,1,2,0,3,0,2,9,2,3,2,0,2,0,7,0,5,0,2,0,2,0,2,2,2,1,2,0,3,0,2,0,2,0,2,0,2,0,2,1,2,0,3,3,2,6,2,3,2,3,2,0,2,9,2,16,6,2,2,4,2,16,4421,42717,35,4148,12,221,3,5761,15,7472,3104,541,1507,4938 };
static uint32_t vt_cjsl_astralIdentifierCodes[] = { 509,0,227,0,150,4,294,9,1368,2,2,1,6,3,41,2,5,0,166,1,574,3,9,9,370,1,154,10,176,2,54,14,32,9,16,3,46,10,54,9,7,2,37,13,2,9,6,1,45,0,13,2,49,13,9,3,2,11,83,11,7,0,161,11,6,9,7,3,56,1,2,6,3,1,3,2,10,0,11,1,3,6,4,4,193,17,10,9,5,0,82,19,13,9,214,6,3,8,28,1,83,16,16,9,82,12,9,9,84,14,5,9,243,14,166,9,71,5,2,1,3,3,2,0,2,1,13,9,120,6,3,6,4,0,29,9,41,6,2,3,9,0,10,10,47,15,406,7,2,7,17,9,57,21,2,13,123,5,4,0,2,1,2,6,2,0,9,9,49,4,2,1,2,4,9,9,330,3,19306,9,135,4,60,6,26,9,1014,0,2,54,8,3,82,0,12,1,19628,1,5319,4,4,5,9,7,3,6,31,3,149,2,1418,49,513,54,5,49,9,0,15,0,23,4,2,14,1361,6,2,16,3,6,2,1,2,4,262,6,10,9,419,13,1495,6,110,6,6,9,4759,9,787719,239 };
// This has a complexity linear to the value of the code. The

// assumption is that looking up astral identifier characters is

// rare.

static bool vt_cjsl_isInAstralIdentifierStartCodes (uint32_t code) {
  uint32_t cur = 0x10000;
  for (unsigned int i = 0; i < sizeof(vt_cjsl_astralIdentifierStartCodes) / sizeof(uint32_t); i += 2) {
    cur += vt_cjsl_astralIdentifierStartCodes[i];
    if (cur > code)
      return false;
    cur += vt_cjsl_astralIdentifierStartCodes[i + 1];
    if (cur >= code)
      return true;
  }
  return false;
}
static bool vt_cjsl_isInAstralIdentifierCodes (uint32_t code) {
  uint32_t cur = 0x10000;
  for (unsigned int i = 0; i < sizeof(vt_cjsl_astralIdentifierCodes) / sizeof(uint32_t); i += 2) {
    cur += vt_cjsl_astralIdentifierCodes[i];
    if (cur > code)
      return false;
    cur += vt_cjsl_astralIdentifierCodes[i + 1];
    if (cur >= code)
      return true;
  }
  return false;
}
// Test whether a given character code starts an identifier.

static bool vt_cjsl_isIdentifierStart(uint32_t code) {
  if (code < 65) return code == 36;
  if (code < 91) return true;
  if (code < 97) return code == 95;
  if (code < 123) return true;
  if (code <= 0xffff) return code >= 0xaa && vt_cjsl_isNonASCIIidentifierStartChar(code);
  return vt_cjsl_isInAstralIdentifierStartCodes(code);
}
// Test whether a given character is part of an identifier.

static bool vt_cjsl_isIdentifierChar(uint32_t code) {
  if (code < 48) return code == 36;
  if (code < 58) return true;
  if (code < 65) return false;
  if (code < 91) return true;
  if (code < 97) return code == 95;
  if (code < 123) return true;
  if (code <= 0xffff) return code >= 0xaa && vt_cjsl_isNonASCIIidentifierChar(code);
  return vt_cjsl_isInAstralIdentifierStartCodes(code) || vt_cjsl_isInAstralIdentifierCodes(code);
}
static inline int vt_cjsl_charCodeByteLen(uint32_t ch) {
  if (ch < 0x10000) return 1;
  return 2;
}
static uint32_t vt_cjsl_fullCharCodeAtLast(uint16_t* bPos) {
  // Gives the UTF char for backtracking surrogates
  uint16_t ch = *bPos;
  if ((ch & 0xFC00) == 0xDC00)
    return (((*(bPos - 1) & 0x3FF) << 10) | (ch & 0x3FF)) + 0x10000;
  return ch;
}
static uint32_t vt_cjsl_fullCharCode(uint16_t ch) {
  // Read UTF Surrogates if necessary
  if ((ch & 0xFC00) == 0xD800)
    return (((ch & 0x3FF) << 10) | (*(vt_cjsl_pos + 1) & 0x3FF)) + 0x10000;
  return ch;
}
static bool vt_cjsl_identifier (uint16_t startCh) {
  uint32_t ch = vt_cjsl_fullCharCode(startCh);
  if (!vt_cjsl_isIdentifierStart(ch) && ch != '\\')
    return false;
  vt_cjsl_pos += vt_cjsl_charCodeByteLen(ch);
  while (ch = vt_cjsl_fullCharCode(*vt_cjsl_pos)) {
    if (vt_cjsl_isIdentifierChar(ch)) {
      vt_cjsl_pos += vt_cjsl_charCodeByteLen(ch);
    }
    else if (ch == '\\') {
      // no identifier escapes support for now
      return false;
    }
    else {
      break;
    }
  }
  return true;
}
static void vt_cjsl_throwIfImportStatement () {
  uint16_t* startPos = vt_cjsl_pos;
  vt_cjsl_pos += 6;
  uint16_t ch = vt_cjsl_commentWhitespace();
  switch (ch) {
    // dynamic import
    case '(':
      if (!vt_cjsl_pushOpenToken(startPos))
        return;
      return;
    // import.meta
    case '.':
      vt_cjsl_syntaxError(5);
      return;
    
    default:
      // no space after "import" -> not an import keyword
      if (vt_cjsl_pos == startPos + 6)
        break;
    case '"':
    case '\'':
    case '{':
    case '*':
      // import statement only permitted at base-level
      if (vt_cjsl_openTokenDepth != 0) {
        vt_cjsl_pos--;
        return;
      }
      // import statements are a syntax error in CommonJS
      vt_cjsl_syntaxError(6);
  }
}
static void vt_cjsl_throwIfExportStatement () {
  vt_cjsl_pos += 6;
  uint16_t* curPos = vt_cjsl_pos;
  uint16_t ch = vt_cjsl_commentWhitespace();
  if (vt_cjsl_pos == curPos && !vt_cjsl_isPunctuator(ch))
    return;
  vt_cjsl_syntaxError(7);
}
static uint16_t vt_cjsl_commentWhitespace () {
  uint16_t ch;
  do {
    ch = *vt_cjsl_pos;
    if (ch == '/') {
      uint16_t next_ch = *(vt_cjsl_pos + 1);
      if (next_ch == '/')
        vt_cjsl_lineComment();
      else if (next_ch == '*')
        vt_cjsl_blockComment();
      else
        return ch;
    }
    else if (!vt_cjsl_isBrOrWs(ch)) {
      return ch;
    }
  } while (vt_cjsl_pos++ < vt_cjsl_end);
  return ch;
}
static void vt_cjsl_templateString () {
  while (vt_cjsl_pos++ < vt_cjsl_end) {
    uint16_t ch = *vt_cjsl_pos;
    if (ch == '$' && *(vt_cjsl_pos + 1) == '{') {
      vt_cjsl_pos++;
      if (!vt_cjsl_pushTemplate())
        return;
      return;
    }
    if (ch == '`')
      return;
    if (ch == '\\')
      vt_cjsl_pos++;
  }
  vt_cjsl_syntaxError(8);
}
static void vt_cjsl_blockComment () {
  vt_cjsl_pos++;
  while (vt_cjsl_pos++ < vt_cjsl_end) {
    uint16_t ch = *vt_cjsl_pos;
    if (ch == '*' && *(vt_cjsl_pos + 1) == '/') {
      vt_cjsl_pos++;
      return;
    }
  }
}
static void vt_cjsl_lineComment () {
  while (vt_cjsl_pos++ < vt_cjsl_end) {
    uint16_t ch = *vt_cjsl_pos;
    if (ch == '\n' || ch == '\r')
      return;
  }
}
static void vt_cjsl_stringLiteral (uint16_t quote) {
  while (vt_cjsl_pos++ < vt_cjsl_end) {
    uint16_t ch = *vt_cjsl_pos;
    if (ch == quote)
      return;
    if (ch == '\\') {
      ch = *++vt_cjsl_pos;
      if (ch == '\r' && *(vt_cjsl_pos + 1) == '\n')
        vt_cjsl_pos++;
    }
    else if (vt_cjsl_isBr(ch))
      break;
  }
  vt_cjsl_syntaxError(9);
}
static uint16_t vt_cjsl_regexCharacterClass () {
  while (vt_cjsl_pos++ < vt_cjsl_end) {
    uint16_t ch = *vt_cjsl_pos;
    if (ch == ']')
      return ch;
    if (ch == '\\')
      vt_cjsl_pos++;
    else if (ch == '\n' || ch == '\r')
      break;
  }
  vt_cjsl_syntaxError(10);
  return '\0';
}
static void vt_cjsl_regularExpression () {
  while (vt_cjsl_pos++ < vt_cjsl_end) {
    uint16_t ch = *vt_cjsl_pos;
    if (ch == '/')
      return;
    if (ch == '[')
      ch = vt_cjsl_regexCharacterClass();
    else if (ch == '\\')
      vt_cjsl_pos++;
    else if (ch == '\n' || ch == '\r')
      break;
  }
  vt_cjsl_syntaxError(11);
}
static uint16_t vt_cjsl_readToWsOrPunctuator (uint16_t ch) {
  do {
    if (vt_cjsl_isBrOrWs(ch) || vt_cjsl_isPunctuator(ch))
      return ch;
  } while (ch = *(++vt_cjsl_pos));
  return ch;
}
// Note: non-asii BR and whitespace checks omitted for perf / footprint

// if there is a significant user need this can be reconsidered

static bool vt_cjsl_isBr (uint16_t c) {
  return c == '\r' || c == '\n';
}
static bool vt_cjsl_isBrOrWs (uint16_t c) {
  return c > 8 && c < 14 || c == 32 || c == 160;
}
static bool vt_cjsl_isBrOrWsOrPunctuatorNotDot (uint16_t c) {
  return c > 8 && c < 14 || c == 32 || c == 160 || vt_cjsl_isPunctuator(c) && c != '.';
}
static bool vt_cjsl_str_eq2 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2) {
  return *vt_cjsl_pos == c1 && *(vt_cjsl_pos + 1) == c2;
}
static bool vt_cjsl_str_eq3 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3) {
  return *vt_cjsl_pos == c1 && *(vt_cjsl_pos + 1) == c2 && *(vt_cjsl_pos + 2) == c3;
}
static bool vt_cjsl_str_eq4 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4) {
  return *vt_cjsl_pos == c1 && *(vt_cjsl_pos + 1) == c2 && *(vt_cjsl_pos + 2) == c3 && *(vt_cjsl_pos + 3) == c4;
}
static bool vt_cjsl_str_eq5 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5) {
  return *vt_cjsl_pos == c1 && *(vt_cjsl_pos + 1) == c2 && *(vt_cjsl_pos + 2) == c3 && *(vt_cjsl_pos + 3) == c4 && *(vt_cjsl_pos + 4) == c5;
}
static bool vt_cjsl_str_eq6 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6) {
  return *vt_cjsl_pos == c1 && *(vt_cjsl_pos + 1) == c2 && *(vt_cjsl_pos + 2) == c3 && *(vt_cjsl_pos + 3) == c4 && *(vt_cjsl_pos + 4) == c5 && *(vt_cjsl_pos + 5) == c6;
}
static bool vt_cjsl_str_eq7 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7) {
  return *vt_cjsl_pos == c1 && *(vt_cjsl_pos + 1) == c2 && *(vt_cjsl_pos + 2) == c3 && *(vt_cjsl_pos + 3) == c4 && *(vt_cjsl_pos + 4) == c5 && *(vt_cjsl_pos + 5) == c6 && *(vt_cjsl_pos + 6) == c7;
}
static bool vt_cjsl_str_eq8 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7, uint16_t c8) {
  return *vt_cjsl_pos == c1 && *(vt_cjsl_pos + 1) == c2 && *(vt_cjsl_pos + 2) == c3 && *(vt_cjsl_pos + 3) == c4 && *(vt_cjsl_pos + 4) == c5 && *(vt_cjsl_pos + 5) == c6 && *(vt_cjsl_pos + 6) == c7 && *(vt_cjsl_pos + 7) == c8;
}
static bool vt_cjsl_str_eq9 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7, uint16_t c8, uint16_t c9) {
  return *vt_cjsl_pos == c1 && *(vt_cjsl_pos + 1) == c2 && *(vt_cjsl_pos + 2) == c3 && *(vt_cjsl_pos + 3) == c4 && *(vt_cjsl_pos + 4) == c5 && *(vt_cjsl_pos + 5) == c6 && *(vt_cjsl_pos + 6) == c7 && *(vt_cjsl_pos + 7) == c8 && *(vt_cjsl_pos + 8) == c9;
}
static bool vt_cjsl_str_eq10 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7, uint16_t c8, uint16_t c9, uint16_t c10) {
  return *vt_cjsl_pos == c1 && *(vt_cjsl_pos + 1) == c2 && *(vt_cjsl_pos + 2) == c3 && *(vt_cjsl_pos + 3) == c4 && *(vt_cjsl_pos + 4) == c5 && *(vt_cjsl_pos + 5) == c6 && *(vt_cjsl_pos + 6) == c7 && *(vt_cjsl_pos + 7) == c8 && *(vt_cjsl_pos + 8) == c9 && *(vt_cjsl_pos + 9) == c10;
}
static bool vt_cjsl_str_eq13 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7, uint16_t c8, uint16_t c9, uint16_t c10, uint16_t c11, uint16_t c12, uint16_t c13) {
  return *vt_cjsl_pos == c1 && *(vt_cjsl_pos + 1) == c2 && *(vt_cjsl_pos + 2) == c3 && *(vt_cjsl_pos + 3) == c4 && *(vt_cjsl_pos + 4) == c5 && *(vt_cjsl_pos + 5) == c6 && *(vt_cjsl_pos + 6) == c7 && *(vt_cjsl_pos + 7) == c8 && *(vt_cjsl_pos + 8) == c9 && *(vt_cjsl_pos + 9) == c10 && *(vt_cjsl_pos + 10) == c11 && *(vt_cjsl_pos + 11) == c12 && *(vt_cjsl_pos + 12) == c13;
}
static bool vt_cjsl_str_eq18 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7, uint16_t c8, uint16_t c9, uint16_t c10, uint16_t c11, uint16_t c12, uint16_t c13, uint16_t c14, uint16_t c15, uint16_t c16, uint16_t c17, uint16_t c18) {
  return *vt_cjsl_pos == c1 && *(vt_cjsl_pos + 1) == c2 && *(vt_cjsl_pos + 2) == c3 && *(vt_cjsl_pos + 3) == c4 && *(vt_cjsl_pos + 4) == c5 && *(vt_cjsl_pos + 5) == c6 && *(vt_cjsl_pos + 6) == c7 && *(vt_cjsl_pos + 7) == c8 && *(vt_cjsl_pos + 8) == c9 && *(vt_cjsl_pos + 9) == c10 && *(vt_cjsl_pos + 10) == c11 && *(vt_cjsl_pos + 11) == c12 && *(vt_cjsl_pos + 12) == c13 && *(vt_cjsl_pos + 13) == c14 && *(vt_cjsl_pos + 14) == c15 && *(vt_cjsl_pos + 15) == c16 && *(vt_cjsl_pos + 16) == c17 && *(vt_cjsl_pos + 17) == c18;
}
static bool vt_cjsl_str_eq22 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7, uint16_t c8, uint16_t c9, uint16_t c10, uint16_t c11, uint16_t c12, uint16_t c13, uint16_t c14, uint16_t c15, uint16_t c16, uint16_t c17, uint16_t c18, uint16_t c19, uint16_t c20, uint16_t c21, uint16_t c22) {
  return *vt_cjsl_pos == c1 && *(vt_cjsl_pos + 1) == c2 && *(vt_cjsl_pos + 2) == c3 && *(vt_cjsl_pos + 3) == c4 && *(vt_cjsl_pos + 4) == c5 && *(vt_cjsl_pos + 5) == c6 && *(vt_cjsl_pos + 6) == c7 && *(vt_cjsl_pos + 7) == c8 && *(vt_cjsl_pos + 8) == c9 && *(vt_cjsl_pos + 9) == c10 && *(vt_cjsl_pos + 10) == c11 && *(vt_cjsl_pos + 11) == c12 && *(vt_cjsl_pos + 12) == c13 && *(vt_cjsl_pos + 13) == c14 && *(vt_cjsl_pos + 14) == c15 && *(vt_cjsl_pos + 15) == c16 && *(vt_cjsl_pos + 16) == c17 && *(vt_cjsl_pos + 17) == c18 && *(vt_cjsl_pos + 18) == c19 && *(vt_cjsl_pos + 19) == c20 && *(vt_cjsl_pos + 20) == c21 && *(vt_cjsl_pos + 21) == c22;
}
static bool vt_cjsl_keywordStart (uint16_t* vt_cjsl_pos) {
  return vt_cjsl_pos == vt_cjsl_source || vt_cjsl_isBrOrWsOrPunctuatorNotDot(*(vt_cjsl_pos - 1));
}
static bool vt_cjsl_readPrecedingKeyword1 (uint16_t* vt_cjsl_pos, uint16_t c1) {
  if (vt_cjsl_pos < vt_cjsl_source) return false;
  return *vt_cjsl_pos == c1 && (vt_cjsl_pos == vt_cjsl_source || vt_cjsl_isBrOrWsOrPunctuatorNotDot(*(vt_cjsl_pos - 1)));
}
static bool vt_cjsl_readPrecedingKeyword2 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2) {
  if (vt_cjsl_pos - 1 < vt_cjsl_source) return false;
  return vt_cjsl_str_eq2(vt_cjsl_pos - 1, c1, c2) && (vt_cjsl_pos - 1 == vt_cjsl_source || vt_cjsl_isBrOrWsOrPunctuatorNotDot(*(vt_cjsl_pos - 2)));
}
static bool vt_cjsl_readPrecedingKeyword3 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3) {
  if (vt_cjsl_pos - 2 < vt_cjsl_source) return false;
  return vt_cjsl_str_eq3(vt_cjsl_pos - 2, c1, c2, c3) && (vt_cjsl_pos - 2 == vt_cjsl_source || vt_cjsl_isBrOrWsOrPunctuatorNotDot(*(vt_cjsl_pos - 3)));
}
static bool vt_cjsl_readPrecedingKeyword4 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4) {
  if (vt_cjsl_pos - 3 < vt_cjsl_source) return false;
  return vt_cjsl_str_eq4(vt_cjsl_pos - 3, c1, c2, c3, c4) && (vt_cjsl_pos - 3 == vt_cjsl_source || vt_cjsl_isBrOrWsOrPunctuatorNotDot(*(vt_cjsl_pos - 4)));
}
static bool vt_cjsl_readPrecedingKeyword5 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5) {
  if (vt_cjsl_pos - 4 < vt_cjsl_source) return false;
  return vt_cjsl_str_eq5(vt_cjsl_pos - 4, c1, c2, c3, c4, c5) && (vt_cjsl_pos - 4 == vt_cjsl_source || vt_cjsl_isBrOrWsOrPunctuatorNotDot(*(vt_cjsl_pos - 5)));
}
static bool vt_cjsl_readPrecedingKeyword6 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6) {
  if (vt_cjsl_pos - 5 < vt_cjsl_source) return false;
  return vt_cjsl_str_eq6(vt_cjsl_pos - 5, c1, c2, c3, c4, c5, c6) && (vt_cjsl_pos - 5 == vt_cjsl_source || vt_cjsl_isBrOrWsOrPunctuatorNotDot(*(vt_cjsl_pos - 6)));
}
static bool vt_cjsl_readPrecedingKeyword7 (uint16_t* vt_cjsl_pos, uint16_t c1, uint16_t c2, uint16_t c3, uint16_t c4, uint16_t c5, uint16_t c6, uint16_t c7) {
  if (vt_cjsl_pos - 6 < vt_cjsl_source) return false;
  return vt_cjsl_str_eq7(vt_cjsl_pos - 6, c1, c2, c3, c4, c5, c6, c7) && (vt_cjsl_pos - 6 == vt_cjsl_source || vt_cjsl_isBrOrWsOrPunctuatorNotDot(*(vt_cjsl_pos - 7)));
}
// Detects one of case, debugger, delete, do, else, in, instanceof, new,

//   return, throw, typeof, void, yield ,await

static bool vt_cjsl_isExpressionKeyword (uint16_t* vt_cjsl_pos) {
  switch (*vt_cjsl_pos) {
    case 'd':
      switch (*(vt_cjsl_pos - 1)) {
        case 'i':
          // void
          return vt_cjsl_readPrecedingKeyword2(vt_cjsl_pos - 2, 'v', 'o');
        case 'l':
          // yield
          return vt_cjsl_readPrecedingKeyword3(vt_cjsl_pos - 2, 'y', 'i', 'e');
        default:
          return false;
      }
    case 'e':
      switch (*(vt_cjsl_pos - 1)) {
        case 's':
          switch (*(vt_cjsl_pos - 2)) {
            case 'l':
              // else
              return vt_cjsl_readPrecedingKeyword1(vt_cjsl_pos - 3, 'e');
            case 'a':
              // case
              return vt_cjsl_readPrecedingKeyword1(vt_cjsl_pos - 3, 'c');
            default:
              return false;
          }
        case 't':
          // delete
          return vt_cjsl_readPrecedingKeyword4(vt_cjsl_pos - 2, 'd', 'e', 'l', 'e');
        default:
          return false;
      }
    case 'f':
      if (*(vt_cjsl_pos - 1) != 'o' || *(vt_cjsl_pos - 2) != 'e')
        return false;
      switch (*(vt_cjsl_pos - 3)) {
        case 'c':
          // instanceof
          return vt_cjsl_readPrecedingKeyword6(vt_cjsl_pos - 4, 'i', 'n', 's', 't', 'a', 'n');
        case 'p':
          // typeof
          return vt_cjsl_readPrecedingKeyword2(vt_cjsl_pos - 4, 't', 'y');
        default:
          return false;
      }
    case 'n':
      // in, return
      return vt_cjsl_readPrecedingKeyword1(vt_cjsl_pos - 1, 'i') || vt_cjsl_readPrecedingKeyword5(vt_cjsl_pos - 1, 'r', 'e', 't', 'u', 'r');
    case 'o':
      // do
      return vt_cjsl_readPrecedingKeyword1(vt_cjsl_pos - 1, 'd');
    case 'r':
      // debugger
      return vt_cjsl_readPrecedingKeyword7(vt_cjsl_pos - 1, 'd', 'e', 'b', 'u', 'g', 'g', 'e');
    case 't':
      // await
      return vt_cjsl_readPrecedingKeyword4(vt_cjsl_pos - 1, 'a', 'w', 'a', 'i');
    case 'w':
      switch (*(vt_cjsl_pos - 1)) {
        case 'e':
          // new
          return vt_cjsl_readPrecedingKeyword1(vt_cjsl_pos - 2, 'n');
        case 'o':
          // throw
          return vt_cjsl_readPrecedingKeyword3(vt_cjsl_pos - 2, 't', 'h', 'r');
        default:
          return false; 
      }
  }
  return false;
}
static bool vt_cjsl_isParenKeyword (uint16_t* curPos) {
  return vt_cjsl_readPrecedingKeyword5(curPos, 'w', 'h', 'i', 'l', 'e') ||
      vt_cjsl_readPrecedingKeyword3(curPos, 'f', 'o', 'r') ||
      vt_cjsl_readPrecedingKeyword2(curPos, 'i', 'f');
}
static bool vt_cjsl_isPunctuator (uint16_t ch) {
  // 23 possible punctuator endings: !%&()*+,-./:;<=>?[]^{}|~
  return ch == '!' || ch == '%' || ch == '&' ||
    ch > 39 && ch < 48 || ch > 57 && ch < 64 ||
    ch == '[' || ch == ']' || ch == '^' ||
    ch > 122 && ch < 127;
}
static bool vt_cjsl_isExpressionPunctuator (uint16_t ch) {
  // 20 possible expression endings: !%&(*+,-.:;<=>?[^{|~
  return ch == '!' || ch == '%' || ch == '&' ||
    ch > 39 && ch < 47 && ch != 41 || ch > 57 && ch < 64 ||
    ch == '[' || ch == '^' || ch > 122 && ch < 127 && ch != '}';
}
static bool vt_cjsl_isExpressionTerminator (uint16_t* curPos) {
  // detects:
  // > ; ) -1 finally catch
  // as all of these followed by a { will indicate a statement brace
  switch (*curPos) {
    case '>':
      return *(curPos - 1) == '=';
    case ';':
    case ')':
      return true;
    case 'h':
      return vt_cjsl_readPrecedingKeyword4(curPos - 1, 'c', 'a', 't', 'c');
    case 'y':
      return vt_cjsl_readPrecedingKeyword6(curPos - 1, 'f', 'i', 'n', 'a', 'l', 'l');
    case 'e':
      return vt_cjsl_readPrecedingKeyword3(curPos - 1, 'e', 'l', 's');
  }
  return false;
}
static void vt_cjsl_bail (uint32_t err) {
  vt_cjsl_error = 1;
  vt_cjsl_parse_error = err;
  vt_cjsl_pos = vt_cjsl_end + 1;
}
static void vt_cjsl_syntaxError (uint32_t code) {
  if (vt_cjsl_error == 0) vt_cjsl_error = code;
  vt_cjsl_parse_error = vt_cjsl_pos - vt_cjsl_source;
  vt_cjsl_pos = vt_cjsl_end + 1;
}
#undef vt_cjsl_STACK_DEPTH
#undef vt_cjsl_MAX_STAR_EXPORTS
#undef vt_cjsl_STAR_EXPORT_STACK_END

#endif
