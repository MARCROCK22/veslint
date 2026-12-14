// Makes importx/lexer/es_module_lexer.h and cjs_module_lexer.h, the C sources of es-module-lexer
// and cjs-module-lexer (what eslint-plugin-import-x reads the JavaScript files with) changed to be
// included in veslint's C unit and to run in several threads:
//   - every name at the top level, macros included, gets a prefix, and the macros are undefined at
//     the end;
//   - the functions are static, and the variables static and one per thread;
//   - the functions only the WebAssembly interface needs are dropped.
//
// Usage: node tools/vendor_module_lexers.mjs ES_MODULE_LEXER_REPO CJS_MODULE_LEXER_REPO
// with the repositories at the versions of the plugin (3.0.5 and 2.3.0).
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const root = path.dirname(import.meta.dirname);
const out = path.join(root, 'importx', 'lexer');

// The text resolved by the conditions of the build the package publishes.
const preprocess = (text, defines) => {
  const lines = [];
  const stack = [];
  const active = () => stack.every(level => level.on);
  for (const line of text.split('\n')) {
    const directive = /^\s*#\s*(ifdef|ifndef|if|elif|else|endif)\b(.*)$/.exec(line);
    if (!directive) {
      if (active()) lines.push(line);
      continue;
    }
    const [, word, rest] = directive;
    const test = condition => {
      const terms = condition.split('&&').map(term => {
        const name = /defined\((\w+)\)/.exec(term)?.[1];
        if (!name) throw new Error(`condition not known: ${condition}`);
        return defines.has(name) !== term.trim().startsWith('!');
      });
      return terms.every(Boolean);
    };
    if (word === 'ifdef' || word === 'ifndef') {
      const on = defines.has(rest.trim()) === (word === 'ifdef');
      stack.push({ on, taken: on });
    } else if (word === 'if') {
      const on = test(rest);
      stack.push({ on, taken: on });
    } else if (word === 'elif') {
      const level = stack.at(-1);
      level.on = !level.taken && test(rest);
      level.taken ||= level.on;
    } else if (word === 'else') {
      const level = stack.at(-1);
      level.on = !level.taken;
      level.taken = true;
    } else {
      stack.pop();
    }
  }
  return lines.join('\n');
};

// Each top-level piece of C: a directive, a comment, or a declaration with its body.
const pieces = text => {
  const found = [];
  let start = 0;
  let depth = 0;
  let i = 0;
  const push = end => {
    if (text.slice(start, end).trim()) found.push(text.slice(start, end).replace(/^\n+/, ''));
    start = end;
  };
  while (i < text.length) {
    const rest = text.slice(i, i + 2);
    if (rest === '//') {
      const end = text.indexOf('\n', i);
      const own = depth === 0 && !text.slice(start, i).trim();
      i = end < 0 ? text.length : end + 1;
      if (own) push(i);
    } else if (rest === '/*') {
      i = text.indexOf('*/', i) + 2;
    } else if (text[i] === '"' || text[i] === "'") {
      const quote = text[i++];
      while (text[i] !== quote) i += text[i] === '\\' ? 2 : 1;
      i++;
    } else if (text[i] === '#' && depth === 0 && !text.slice(start, i).trim()) {
      while (true) {
        const end = text.indexOf('\n', i);
        i = end < 0 ? text.length : end + 1;
        if (end < 0 || text[end - 1] !== '\\') break;
      }
      push(i);
    } else if ('{('.includes(text[i])) {
      depth++;
      i++;
    } else if ('})'.includes(text[i])) {
      depth--;
      i++;
      // The end of a function: a brace that no `;` follows.
      if (depth === 0 && text[i - 1] === '}' && /\)\s*\{/.test(text.slice(start, i)) && !/^\s*;/.test(text.slice(i))) push(i);
    } else if (text[i] === ';' && depth === 0) {
      i++;
      push(i);
    } else {
      i++;
    }
  }
  return found;
};

const header = /^((?:static|inline|const|enum|struct|__attribute__\s*\(\([^)]*(?:\([^)]*\))?\)\))\s+)*([A-Za-z_]\w*)\s*(\**)\s*(\w+)\s*\(/;

const vendor = ({ name, version, files, defines, prefix, keep, drop, edits, license }) => {
  let text = files.map(file => preprocess(fs.readFileSync(file, 'utf8'), defines)).join('\n');
  for (const [from, to] of edits) {
    if (!text.includes(from)) throw new Error(`${name}: not found: ${from}`);
    text = text.replaceAll(from, to);
  }
  const names = new Set();
  const macros = new Set();
  const kept = [];
  const defined = new Set();
  for (let piece of pieces(text)) {
    if (/^\/\//.test(piece) || /^\s*$/.test(piece)) {
      kept.push(piece);
      continue;
    }
    if (piece.startsWith('#')) {
      const macro = /^#define\s+(\w+)/.exec(piece)?.[1];
      if (macro) {
        names.add(macro);
        macros.add(macro);
      }
      if (!/^#include\s+"/.test(piece)) kept.push(piece);
      continue;
    }
    if (/^(extern|_Static_assert)\b/.test(piece)) continue;
    const typedef = /^typedef\s+[\s\S]*?(\w+);\s*$/.exec(piece)?.[1];
    if (typedef) {
      names.add(typedef);
      kept.push(piece);
      continue;
    }
    const type = /^(struct|enum)\s+(\w+)\s*\{/.exec(piece);
    if (type) {
      names.add(type[2]);
      if (type[1] === 'enum') {
        for (const [, constant] of piece.replace(/\/\/.*$/gm, '').slice(piece.indexOf('{') + 1).matchAll(/(\w+)\s*(?:=\s*\w+)?\s*[,}]/g)) names.add(constant);
      }
      kept.push(piece);
      continue;
    }
    const fn = header.exec(piece);
    if (fn && !piece.startsWith('void (*')) {
      const id = fn[4];
      if (drop.has(id)) {
        while (/^\s*\/\//.test(kept.at(-1) ?? '')) kept.pop();
        continue;
      }
      names.add(id);
      if (piece.trimEnd().endsWith('}')) defined.add(id);
      kept.push(/^static\b/.test(piece) ? piece : `static ${piece}`);
      continue;
    }
    // A variable.
    const bareHead = piece.replace(/=[\s\S]*$/, ';');
    const variable = /^void \(\*(\w+)\)/.exec(piece)?.[1] ?? /(\w+)\s*(?:\[\w*\]\s*)*;\s*$/.exec(bareHead)?.[1];
    if (!variable) throw new Error(`${name}: not read: ${piece}`);
    const again = names.has(variable);
    names.add(variable);
    if (again && !/=/.test(piece)) continue;
    const bare = piece.replace(/^static\s+/, '');
    kept.push(`static ${keep.has(variable) ? '' : '_Thread_local '}${bare}`);
  }
  text = kept.join('\n').replace(/\n{3,}/g, '\n\n');
  text = text.replace(/\/\/[^\n]*|\/\*[\s\S]*?\*\/|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|^#include.*$|[A-Za-z_]\w*/gm, token => (names.has(token) ? prefix + token : token));
  const undefs = [...macros].map(macro => `#undef ${prefix}${macro}`).join('\n');
  const guard = `VESLINT_${name.toUpperCase().replaceAll('-', '_')}_H`;
  return `// ${name} ${version}, changed by tools/vendor_module_lexers.mjs: do not edit. Its license:
//
${license.trim().split('\n').map(line => `// ${line}`.trimEnd()).join('\n')}
#ifndef ${guard}
#define ${guard}

${text}
${undefs}

#endif
`;
};

const tag = repo => execFileSync('git', ['-C', repo, 'describe', '--tags'], { encoding: 'utf8' }).trim();
const [es, cjs] = process.argv.slice(2).map(repo => path.resolve(repo));

fs.writeFileSync(path.join(out, 'es_module_lexer.h'), vendor({
  name: 'es-module-lexer',
  version: tag(es),
  files: [path.join(es, 'src', 'lexer.h'), path.join(es, 'src', 'lexer.c')],
  defines: new Set(['LEX_TS']),
  prefix: 'vt_esl_',
  keep: new Set(['KEYWORDS', 'STANDARD_IMPORT', 'IMPORT_META']),
  drop: new Set(['e', 'is', 'ie', 'ss', 'se', 'it', 'ai', 'id', 'ip', 'rt', 'te', 'rts', 'es', 'ee', 'els', 'ele', 'et', 'eii', 'eit', 'ess', 'ri', 're', 'f', 'ms', 'ra', 'aks', 'ake', 'avs', 'ave', 'rsa', 'setSource']),
  edits: [
    ['const char16_t* source = (void*)&__heap_base;', 'const char16_t* source = NULL;'],
    // The limit as an address of 64 bits (the arena of vt_lex_es_module, which is made again
    // larger, as the asm.js build does, when the records do not fit).
    ['void sal (uint32_t limit) {', 'void sal (uintptr_t limit) {'],
    // Aligned for the pointers of 64 bits of the records.
    ['analysis_base = (void*)(source + (utf16Len | 1) + 1);', 'analysis_base = (void*)(((uintptr_t)(source + utf16Len + 1) + 15) & ~(uintptr_t)15);'],
  ],
  license: fs.readFileSync(path.join(es, 'LICENSE'), 'utf8'),
}));

fs.writeFileSync(path.join(out, 'cjs_module_lexer.h'), vendor({
  name: 'cjs-module-lexer',
  version: tag(cjs),
  files: [path.join(cjs, 'include-wasm', 'cjs-module-lexer.h'), path.join(cjs, 'src', 'lexer.c')],
  defines: new Set(),
  prefix: 'vt_cjsl_',
  keep: new Set(['STANDARD_IMPORT', 'IMPORT_META', '__empty_char', 'EMPTY_CHAR', 'astralIdentifierStartCodes', 'astralIdentifierCodes']),
  drop: new Set(['sa', 'e', 'es', 'ee', 'res', 'ree', 'us', 'ue', 're', 'rre', 'ru', '_addExport', '_addReexport', '_addUnsafeGetter', '_clearReexports']),
  edits: [
    ['const uint16_t* source = (void*)&__heap_base;', ''],
    [' = &_addExport;', ';'],
    [' = &_addReexport;', ';'],
    [' = &_addUnsafeGetter;', ';'],
    [' = &_clearReexports;', ';'],
    // The address of a variable of the thread is not a constant.
    ['const StarExportBinding* STAR_EXPORT_STACK_END = &starExportStack_[MAX_STAR_EXPORTS - 1];', '#define STAR_EXPORT_STACK_END (&starExportStack_[MAX_STAR_EXPORTS - 1])'],
  ],
  license: fs.readFileSync(path.join(cjs, 'LICENSE'), 'utf8'),
}));
