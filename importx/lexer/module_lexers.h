// What importx/module_lexer.v asks of the two lexers: the source goes in as UTF-8 and the positions
// come out as bytes, with the UTF-16 units of the lexers in between.
#ifndef VESLINT_MODULE_LEXERS_H
#define VESLINT_MODULE_LEXERS_H

#include <stdint.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include "es_module_lexer.h"
#include "cjs_module_lexer.h"

// Units the lexers may read before and after the source.
#define VT_ML_PAD 32

// A source in UTF-16. `bytes` are the bytes of each unit, or NULL when they are the same.
typedef struct {
	uint16_t *memory;
	uint16_t *units;
	uint32_t length;
	uint32_t *bytes;
} vt_ml_source;

static vt_ml_source vt_ml_source_new(const char *text, int length) {
	vt_ml_source out = {0};
	out.memory = (uint16_t *)malloc(((size_t)length + 2 * VT_ML_PAD) * 2);
	if (out.memory == NULL) return out;
	memset(out.memory, 0, VT_ML_PAD * 2);
	out.units = out.memory + VT_ML_PAD;
	const unsigned char *s = (const unsigned char *)text;
	int i = 0;
	while (i < length && s[i] < 0x80) {
		out.units[i] = s[i];
		i++;
	}
	uint32_t n = (uint32_t)i;
	if (i < length) {
		out.bytes = (uint32_t *)malloc(((size_t)length + 1) * sizeof(uint32_t));
		if (out.bytes == NULL) {
			free(out.memory);
			out.memory = NULL;
			return out;
		}
		for (uint32_t k = 0; k < n; k++) out.bytes[k] = k;
		while (i < length) {
			uint32_t c = s[i];
			int size = c < 0x80 ? 1 : c < 0xe0 ? 2 : c < 0xf0 ? 3 : 4;
			if (i + size > length) size = length - i;
			if (c >= 0x80) {
				c &= size == 2 ? 0x1f : size == 3 ? 0x0f : 0x07;
				for (int k = 1; k < size; k++) c = c << 6 | (s[i + k] & 0x3f);
			}
			out.bytes[n] = (uint32_t)i;
			if (c >= 0x10000) {
				out.units[n++] = (uint16_t)(0xd800 + ((c - 0x10000) >> 10));
				out.bytes[n] = (uint32_t)i;
				out.units[n++] = (uint16_t)(0xdc00 + ((c - 0x10000) & 0x3ff));
			} else {
				out.units[n++] = (uint16_t)c;
			}
			i += size;
		}
		out.bytes[n] = (uint32_t)length;
	}
	out.length = n;
	memset(out.units + n, 0, VT_ML_PAD * 2);
	return out;
}

static void vt_ml_source_free(vt_ml_source *source) {
	free(source->memory);
	free(source->bytes);
}

// The kinds of an import (vt_esl_ImportType) in one row of the result.
typedef struct {
	int32_t start;
	int32_t end;
	int32_t statement_start;
	uint8_t kind; // 3: import.meta; 2, 5 and 7: dynamic; 8: export *; the rest, static
	bool text;    // the specifier is a string, or a template without substitutions
	bool type_only;
} vt_ml_import;

typedef struct {
	int32_t start;
	int32_t end;
	int32_t local_start; // -1 without a local name
	int32_t local_end;
	int32_t statement_start;
	int32_t import_index; // -1 without one
	uint8_t kind;         // 1: of the module; 2: from another one; 3: export *
	uint8_t imported;     // 0: a name; 1: the default; 2 and 3: the namespace
	bool type_only;
} vt_ml_export;

// The keys and the values of the attributes of the static imports, for their escapes.
typedef struct {
	int32_t start;
	int32_t end;
} vt_ml_text;

typedef struct {
	bool parsed;
	bool module_syntax;
	int32_t import_count;
	int32_t export_count;
	int32_t text_count;
	vt_ml_import *imports;
	vt_ml_export *exports;
	vt_ml_text *texts;
} vt_ml_module;

static int32_t vt_ml_byte(const vt_ml_source *source, const uint16_t *at) {
	if (at == NULL) return -1;
	ptrdiff_t unit = at - source->units;
	if (unit < 0) unit = 0;
	if (unit > (ptrdiff_t)source->length) unit = source->length;
	return source->bytes == NULL ? (int32_t)unit : (int32_t)source->bytes[unit];
}

// vt_lex_es_module is `parse` of es-module-lexer.
static vt_ml_module vt_lex_es_module(const char *text, int length) {
	vt_ml_module out = {0};
	vt_ml_source source = vt_ml_source_new(text, length);
	if (source.memory == NULL) return out;
	// The lexer writes its records after the source: the units are copied to the start of an arena,
	// which is made again larger when they do not fit.
	size_t room = ((size_t)source.length + 2 * VT_ML_PAD) * 2 + 16;
	size_t records = (size_t)source.length * 4 + 4096;
	char *arena = NULL;
	for (;;) {
		arena = (char *)malloc(room + records);
		if (arena == NULL) break;
		memcpy(arena, source.memory, ((size_t)source.length + 2 * VT_ML_PAD) * 2);
		vt_esl_source = (const vt_esl_char16_t *)(arena + VT_ML_PAD * 2);
		vt_esl_sa(source.length);
		vt_esl_sal((uintptr_t)arena + room + records);
		// The records start after what the lexer may read past the source.
		vt_esl_analysis_base = (void *)(((uintptr_t)arena + room - 1) & ~(uintptr_t)15);
		vt_esl_analysis_head = vt_esl_analysis_base;
		out.parsed = vt_esl_parse();
		if (out.parsed || vt_esl_parse_error != (uint32_t)-1) break;
		free(arena);
		arena = NULL;
		records *= 4;
	}
	if (arena == NULL || !out.parsed) {
		out.parsed = false;
		free(arena);
		vt_ml_source_free(&source);
		return out;
	}
	out.module_syntax = vt_esl_hasModuleSyntax;
	for (vt_esl_Import *it = vt_esl_first_import; it != NULL; it = it->next) {
		out.import_count++;
		for (vt_esl_Attribute *a = it->attributes; a != NULL; a = a->next) out.text_count += 2;
	}
	for (vt_esl_Export *it = vt_esl_first_export; it != NULL; it = it->next) out.export_count++;
	out.imports = (vt_ml_import *)calloc((size_t)out.import_count + 1, sizeof(vt_ml_import));
	out.exports = (vt_ml_export *)calloc((size_t)out.export_count + 1, sizeof(vt_ml_export));
	out.texts = (vt_ml_text *)calloc((size_t)out.text_count + 1, sizeof(vt_ml_text));
	ptrdiff_t shift = source.units - (const uint16_t *)vt_esl_source;
#define VT_ML_AT(at) vt_ml_byte(&source, (at) == NULL ? NULL : (const uint16_t *)(at) + shift)
	int32_t i = 0;
	int32_t texts = 0;
	for (vt_esl_Import *it = vt_esl_first_import; it != NULL; it = it->next, i++) {
		vt_ml_import *row = &out.imports[i];
		row->start = VT_ML_AT(it->start);
		row->end = VT_ML_AT(it->vt_esl_end);
		row->statement_start = VT_ML_AT(it->statement_start);
		row->kind = (uint8_t)it->import_ty;
		row->text = (it->string_flags & vt_esl_SafeString) != 0;
		row->type_only = it->type_only;
		for (vt_esl_Attribute *a = it->attributes; a != NULL; a = a->next) {
			out.texts[texts].start = VT_ML_AT(a->key_start);
			out.texts[texts++].end = VT_ML_AT(a->key_end);
			out.texts[texts].start = VT_ML_AT(a->value_start);
			out.texts[texts++].end = VT_ML_AT(a->value_end);
		}
	}
	i = 0;
	for (vt_esl_Export *it = vt_esl_first_export; it != NULL; it = it->next, i++) {
		vt_ml_export *row = &out.exports[i];
		row->start = VT_ML_AT(it->start);
		row->end = VT_ML_AT(it->vt_esl_end);
		row->local_start = VT_ML_AT(it->local_start);
		row->local_end = VT_ML_AT(it->local_end);
		row->statement_start = VT_ML_AT(it->statement_start);
		row->import_index = (int32_t)it->import_index;
		row->kind = it->export_ty;
		row->imported = it->import_name_ty & 3;
		row->type_only = (it->import_name_ty & 4) != 0;
	}
#undef VT_ML_AT
	free(arena);
	vt_ml_source_free(&source);
	return out;
}

static void vt_ml_module_free(vt_ml_module *module) {
	free(module->imports);
	free(module->exports);
	free(module->texts);
}

static void vt_ml_nothing(const uint16_t *start, const uint16_t *end) {
	(void)start;
	(void)end;
}

static void vt_ml_no_reexports(void) {}

// vt_lex_cjs_module says whether `parse` of cjs-module-lexer takes the text.
static bool vt_lex_cjs_module(const char *text, int length) {
	vt_ml_source source = vt_ml_source_new(text, length);
	if (source.memory == NULL) return false;
	vt_cjsl_clearReexports = vt_ml_no_reexports;
	uint32_t error = vt_cjsl_parseCJS(source.units, source.length, vt_ml_nothing, vt_ml_nothing,
		vt_ml_nothing, vt_ml_no_reexports);
	vt_ml_source_free(&source);
	return error == 0;
}

#endif
