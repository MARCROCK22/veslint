import { URL as NodeURL } from 'node:url';
import type { URL as OnlyType } from 'node:url';

declare let isValid: boolean;
declare let other: boolean;
declare const input: string;
declare const base: string | undefined;
declare const parts: string[];
declare const state: { isValid: boolean };
const object = { a: 1 };
const list = [input];
const symbol = Symbol('a');
const text = 'https://example.com';
const alias = text;

export function first(): boolean {
  try {
    new URL(input);
    return true;
  } catch {
    return false;
  }
}

export function second(): boolean {
  try {
    new NodeURL(input, base);
    return false;
  } catch (error) {
    return true;
  }
}

export function assigned() {
  try {
    new URL(input);
    isValid = true;
  } catch {
    isValid = false;
  }

  try { new URL((input, base!)); isValid = false } catch { isValid = true }

  if (input) try {
    new URL(alias);
    isValid = true;
  } catch {
    isValid = false;
  }

  try {
    new URL(input);
    isValid = true;
  } catch {
    other = false;
  }

  try {
    new URL(input);
    state.isValid = true;
  } catch {
    state.isValid = false;
  }

  try {
    new URL(input);
    isValid ||= true;
  } catch {
    isValid = false;
  }

  try {
    let isValid;
    new URL(input);
    isValid = true;
  } catch {
    isValid = false;
  }
}

export function comments(): boolean {
  try {
    new URL(input); // throws
    return true;
  } catch {
    return false;
  }
}

export function same(): boolean {
  try {
    new URL(input);
    return true;
  } catch {
    return true;
  }
}

export function mixed(): boolean | void {
  try {
    new URL(input);
    return true;
  } catch {
    isValid = false;
  }
}

export function notBoolean(): unknown {
  try {
    new URL(input);
    return !0;
  } catch {
    return false;
  }
}

export function more(): boolean {
  try {
    new URL(input);
    return true;
  } catch {
    return false;
  } finally {
    isValid = true;
  }
}

export function pattern(): boolean {
  try {
    new URL(input);
    return true;
  } catch ({ message }: any) {
    return false;
  }
}

export function longer(): boolean {
  try {
    const url = new URL(input);
    return true;
  } catch {
    console.log(1);
    return false;
  }
}

// What the arguments convert to a string
export const checks = [
  () => { try { new URL(object as never); return true; } catch { return false; } },
  () => { try { new URL({} as never); return true; } catch { return false; } },
  () => { try { new URL(symbol as never); return true; } catch { return false; } },
  () => { try { new URL(Symbol.iterator as never); return true; } catch { return false; } },
  () => { try { new URL(list as never); return true; } catch { return false; } },
  () => { try { new URL([input] as never); return true; } catch { return false; } },
  () => { try { new URL([object] as never); return true; } catch { return false; } },
  () => { try { new URL(`${input}`); return true; } catch { return false; } },
  () => { try { new URL(`a:b`); return true; } catch { return false; } },
  () => { try { new URL(String.raw`a`); return true; } catch { return false; } },
  () => { try { new URL('a' + input); return true; } catch { return false; } },
  () => { try { new URL('a' + 'b'); return true; } catch { return false; } },
  () => { try { new URL(input!, base as string); return true; } catch { return false; } },
  () => { try { new URL(state.isValid as never); return true; } catch { return false; } },
  () => { try { new URL((object as any).a); return true; } catch { return false; } },
  () => { try { new URL(({ a: input }).a); return true; } catch { return false; } },
  () => { try { new URL(parts.join('')); return true; } catch { return false; } },
  () => { try { new URL(...(parts as [string])); return true; } catch { return false; } },
  () => { try { new URL(input, base, 1 as never); return true; } catch { return false; } },
  () => { try { new (URL)(input); return true; } catch { return false; } },
  () => { try { new URL; return true; } catch { return false; } },
  () => { try { URL(input as never); return true; } catch { return false; } },
  () => { try { new URL((class {}) as never); return true; } catch { return false; } },
  () => { try { new URL(input ? input : 'a:b'); return true; } catch { return false; } },
  () => { try { new URL((() => input) as never); return true; } catch { return false; } },
];

export function types(value: string) {
  type URL = string;
  const typed: URL = value;
  try {
    new URL(typed);
    return true;
  } catch {
    return false;
  }
}

export function shadowed(value: string, URL: new (value: string) => object, only: OnlyType) {
  try {
    new URL(value);
    return true;
  } catch {
    return false;
  }
}
