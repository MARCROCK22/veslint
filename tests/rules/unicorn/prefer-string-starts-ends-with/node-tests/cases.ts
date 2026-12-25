const text = "abc";
export function run0() { return/^a/.test(text); }
export function run1() { try { throw/^a/.test(text); } catch (value) { return value; } }
export function run2() { function* values() { yield/^a/.test(text); } return values().next().value; }
export function run3() { switch (true) { case/^a/.test(text): return true; default: return false; } }
export function run4() { for (const value of/^a/.test(text) ? [true] : [false]) { return value; } }
export function run5() { return/c$/.test(text); }
export function run6() { try { throw/c$/.test(text); } catch (value) { return value; } }
export function run7() { function* values() { yield/c$/.test(text); } return values().next().value; }
export function run8() { switch (true) { case/c$/.test(text): return true; default: return false; } }
export function run9() { for (const value of/c$/.test(text) ? [true] : [false]) { return value; } }
export function run10() { return(0) === text.indexOf("a"); }
export function run11() { try { throw(0) === text.indexOf("a"); } catch (value) { return value; } }
export function run12() { function* values() { yield(0) === text.indexOf("a"); } return values().next().value; }
export function run13() { switch (true) { case(0) === text.indexOf("a"): return true; default: return false; } }
export function run14() { for (const value of(0) === text.indexOf("a") ? [true] : [false]) { return value; } }
export function run15() { return("a") === text.slice(0, 1); }
export function run16() { try { throw("a") === text.slice(0, 1); } catch (value) { return value; } }
export function run17() { function* values() { yield("a") === text.slice(0, 1); } return values().next().value; }
export function run18() { switch (true) { case("a") === text.slice(0, 1): return true; default: return false; } }
export function run19() { for (const value of("a") === text.slice(0, 1) ? [true] : [false]) { return value; } }
export function run20() { return("c") === text.slice(-1); }
export function run21() { try { throw("c") === text.slice(-1); } catch (value) { return value; } }
export function run22() { function* values() { yield("c") === text.slice(-1); } return values().next().value; }
export function run23() { switch (true) { case("c") === text.slice(-1): return true; default: return false; } }
export function run24() { for (const value of("c") === text.slice(-1) ? [true] : [false]) { return value; } }
export function run25(text) { return/^a/.test(text); }
export function run26(text) { try { throw/^a/.test(text); } catch (value) { return value; } }
export function run27(text) { function* values() { yield/^a/.test(text); } return values().next().value; }
export function run28(text) { switch (true) { case/^a/.test(text): return true; default: return false; } }
export function run29(text) { for (const value of/^a/.test(text) ? [true] : [false]) { return value; } }
export function run30() { return typeof(/^a/.test(text)); }
export function run31() { return void(/^a/.test(text)); }
export function run32() { const result = []; for (const key in/^a/.test(text) ? {matched: 1} : {}) { result.push(key); } return JSON.stringify(result); }
export function run33() { return (/^a/.test(text))in{true: 1}; }
export function run34() { return typeof((0) === text.indexOf("a")); }
export function run35() { return void((0) === text.indexOf("a")); }
export function run36() { const result = []; for (const key in(0) === text.indexOf("a") ? {matched: 1} : {}) { result.push(key); } return JSON.stringify(result); }
export function run37() { return ((0) === text.indexOf("a"))in{true: 1}; }
export function run38() { return typeof(("a") === text.slice(0, 1)); }
export function run39() { return void(("a") === text.slice(0, 1)); }
export function run40() { const result = []; for (const key in("a") === text.slice(0, 1) ? {matched: 1} : {}) { result.push(key); } return JSON.stringify(result); }
export function run41() { return (("a") === text.slice(0, 1))in{true: 1}; }
typeof/^a/.test(text);
void/^a/.test(text);
export async function run42() { return await/^a/.test(text); }
export async function run43() { return await((0) === text.indexOf("a")); }
export async function run44() { return await(("a") === text.slice(0, 1)); }
let calls = 0;
export function run45() { return/^a/.test((calls++, "abc")); }
export function run46() { return(0) === (calls++, "abc").indexOf("a"); }
export function run47() { return("a") === (calls++, "abc").slice(0, 1); }
declare function read(): string; declare function search(): string; declare const value: any;
String(read(/* receiver */)).indexOf(String(search(/* search */))) === 0;
String(read(/* receiver */)).slice(0, 1) === (/* search */ "a");
String(read(/* receiver */)).slice(-1) !== (/* search */ "a");
let needle: string = "a"; function change() { needle = "ab"; return "ab"; }
(/* search */ needle) === String(change(/* receiver */)).slice(0, needle.length);
needle === String(change()).slice(0, needle.length);
String(change()).slice(0, needle.length) === needle;
needle !== String(change()).slice(0, needle.length);
String(change()).slice(0, needle.length) !== needle;
needle == String(change()).slice(0, needle.length);
String(change()).slice(0, needle.length) == needle;
needle != String(change()).slice(0, needle.length);
String(change()).slice(0, needle.length) != needle;
/^foo/.test(String(value));
/^foo/g.test(String(value));
/^foo/d.test(String(value));
/^foo/s.test(String(value));
/^foo/u.test(String(value));
/^foo/v.test(String(value));
/^foo/y.test(String(value));
/^foo/gy.test(String(value));
/^foo/dsy.test(String(value));
/^foo/uy.test(String(value));
/^foo/vy.test(String(value));
/foo$/.test(String(value));
/foo$/g.test(String(value));
/foo$/d.test(String(value));
/foo$/s.test(String(value));
/foo$/u.test(String(value));
/foo$/v.test(String(value));
/foo$/y.test(String(value));
/foo$/gy.test(String(value));
/foo$/dsy.test(String(value));
/foo$/uy.test(String(value));
/foo$/vy.test(String(value));
/^undefined/.test(value?.text);
/undefined$/.test((value?.text));
/^undefined/.test(value?.read().text);
/^undefined/.test(value.read?.().text);
const nothing: string = null; /^null/.test(nothing);
const missing: string = undefined; /undefined$/.test(missing);
/^null/.test(null as unknown as string);
function accepts(value) { return /^false/.test(value); } accepts(false);
