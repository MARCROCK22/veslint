import escapeStringRegexp from 'escape-string-regexp';
import {default as escapeDefault, other as escapeOther} from 'escape-string-regexp';
import * as escapeNamespace from 'escape-string-regexp';
import lodashEscape from 'lodash.escaperegexp';
import lodashPath from 'lodash/escapeRegExp';
import lodash_, {escapeRegExp, escapeRegExp as renamed, 'escapeRegExp' as quoted, default as lodashDefault, trim} from 'lodash';
import * as lodashNamespace from 'lodash-es';
import type {escapeRegExp as typeOnly} from 'lodash';
import escapeEquals = require('escape-string-regexp');
import {escapeRegExp as foreign} from './lodash';
declare const text: string, any_: any, unknown_: unknown, union: string | number, list: string[], custom: {replace(a: RegExp, b: string): string}, object: {text: string};
declare const require: (name: string) => any;

export const patterns = [text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), text.replace(/[\\^$.*+?()[\]{}|]/g, '\\$&'), text.replace(/[-.*+?^$()|]/g, '\\$&'), text.replace(/[.*+?^$()|-]/g, '\\$&'), text.replace(/[.*+?^$()|\-\/]/gu, `\\$&`), text.replace(/[|\\{}()[\]^$+*?.]/g, '\\$&'), text.replace(/[|\\{}()[\]^$+*?.]/gi, "\\$&")];
export const notPatterns = [text.replace(/[.*+?^${}()|[\]\\]/, '\\$&'), text.replace(/[.*+?^${}()|[\]\\]/gy, '\\$&'), text.replace(/[.*+?^$]/g, '\\$&'), text.replace(/[.*+?^$(]/g, '\\$&'), text.replace(/[^.*+?^${}()|[\]\\]/g, '\\$&'), text.replace(/[a.*+?^${}()|[\]\\]/g, '\\$&'), text.replace(/([.*+?^${}()|[\]\\])/g, '\\$1'), text.replace(/[.*+?^${}()|[\]\\]/g, '$&'), text.replace(/[.*+?^${}()|[\]\\]/g, '\\\\$&'), text.replace(/[.*+?^${}()|[\]\\]+/g, '\\$&'), text.replace(/[.-|*+?^${}()]/g, '\\$&'), text.replace(/[\s.*+?^${}()|]/g, '\\$&')];
export const forms = [text.replaceAll(/[.*+?^${}()|[\]\\]/g, '\\$&'), text?.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), text.replace?.(/[.*+?^${}()|[\]\\]/g, '\\$&'), text['replace'](/[.*+?^${}()|[\]\\]/g, '\\$&'), text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&', 1 as never), text.replace(/[.*+?^${}()|[\]\\]/g, x => `\\${x}`), text.replace((/[.*+?^${}()|[\]\\]/g), ('\\$&')), text.replace(/[.*+?^${}()|[\]\\]/g as RegExp, '\\$&')];
export const receivers = [any_.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), (unknown_ as string).replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), (union as string).replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), custom.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), object.text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'a.b'.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), (text, text).replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), (text + 'a').replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), text.trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&').trim(), ((text)).replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), ([] as any).replace(/[.*+?^${}()|[\]\\]/g, '\\$&')];
export const comments = [text /* c */ .replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), text.replace(/[.*+?^${}()|[\]\\]/g, /* c */ '\\$&'), /* c */ text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') /* c */, escapeRegExp(/* c */ text), escapeRegExp(text) /* c */];
export class Text extends String {
	escape() { return super.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'); }
}

export const functions = [escapeStringRegexp(text), escapeDefault(text), escapeOther(text), escapeNamespace(text), lodashEscape(text), lodashPath(text), escapeRegExp(text), renamed(text), quoted(text), trim(text), typeOnly(text), escapeEquals(text), foreign(text)];
export const lodashes = [lodash_.escapeRegExp(text), lodashDefault.escapeRegExp(text), lodashNamespace.escapeRegExp(text), lodashNamespace.default.escapeRegExp(text), lodash_.trim(text), lodash_['escapeRegExp'](text), lodash_?.escapeRegExp(text), lodash_.escapeRegExp?.(text), _.escapeRegExp(text), lodash.escapeRegExp(text), other.escapeRegExp(text), window._.escapeRegExp(text)];
export const args = [escapeRegExp(), escapeRegExp(text, text), escapeRegExp(...[text]), escapeRegExp((text, text)), escapeRegExp((text)), escapeRegExp?.(text), escapeRegExp(text)!, new RegExp(escapeRegExp(text)), escapeRegExp(escapeRegExp(text)), escapeRegExp(text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')), escapeRegExp<string>(text)];
export const values = [escapeRegExp(1), escapeRegExp('a'), escapeRegExp(`a${1}`), escapeRegExp(null), escapeRegExp(undefined), escapeRegExp([]), escapeRegExp({}), escapeRegExp(/a/), escapeRegExp(any_), escapeRegExp(unknown_), escapeRegExp(union), escapeRegExp(list), escapeRegExp(list[0]), escapeRegExp(list.length), escapeRegExp(object.text), escapeRegExp(object), escapeRegExp(String(1)), escapeRegExp(() => 1), escapeRegExp(1 as any), escapeRegExp(void 0), escapeRegExp(list.join('|')), _.escapeRegExp(1), escapeStringRegexp(list.length)];

export const early = [requiredEscape(text), requiredLodash.escapeRegExp(text), destructured(text)];
var requiredEscape = require('escape-string-regexp');
const requiredLodash = require('lodash'), {escapeRegExp: destructured, 'escapeRegExp': stringKey, escapeRegExp: withDefault = 1, trim: requiredTrim, ...rest} = require('lodash-es');
const {escapeRegExp: notLodash} = require('./lodash'), {escapeRegExp: notRequired} = _, [fromArray] = require('lodash'), dynamic = require('escape-string-regexp' as string), template = require(`escape-string-regexp`), twoArguments = (require as any)('lodash', 1);
export const late = [requiredEscape(text), requiredLodash.escapeRegExp(text), destructured(text), stringKey(text), withDefault(text), requiredTrim(text), rest.escapeRegExp(text), notLodash(text), notRequired(text), fromArray(text), dynamic(text), template(text), twoArguments.escapeRegExp(text), requiredLodash(text), requiredEscape.escapeRegExp(text)];
export function shadowed(escapeRegExp: any, _: any, requiredLodash: any) {
	const lodash = 1 as any;
	return [escapeRegExp(text), _.escapeRegExp(text), requiredLodash.escapeRegExp(text), lodash.escapeRegExp(text)];
}
export function local() {
	const {escapeRegExp} = require('lodash');
	const _ = require('lodash');
	return [escapeRegExp(text), _.escapeRegExp(text)];
}
