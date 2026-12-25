declare function getText(): string;
({text: "abba"}.text.replaceAll("a", "x")).replaceAll("b", "x");
getText(/* receiver */).replaceAll("a", "x").replaceAll("b", "x");
getText(/* receiver */).replace(/a/g, "x").replaceAll("b", (/* replacement */ "x"));
export function read0() {return(getText(/* keep */).replaceAll("a", "x")).replaceAll("b", "x");}
export function read1() {try {throw(getText(/* keep */).replaceAll("a", "x")).replaceAll("b", "x");} catch (value) {return value;}}
export function read2() {return typeof(getText(/* keep */).replaceAll("a", "x")).replaceAll("b", "x");}
export function read3() {return void(getText(/* keep */).replaceAll("a", "x")).replaceAll("b", "x");}
export function read4() {function* values() {yield(getText(/* keep */).replaceAll("a", "x")).replaceAll("b", "x");} return values().next().value;}
export function read5() {switch ("xxxx") {case(getText(/* keep */).replaceAll("a", "x")).replaceAll("b", "x"): return true; default: return false;}}
export function read6() {for (const value of(getText(/* keep */).replaceAll("a", "x")).replaceAll("b", "x") ? [true] : [false]) {return value;}}
export function read7() {for (const key in(getText(/* keep */).replaceAll("a", "x")).replaceAll("b", "x") ? {matched: true} : {}) {return key;}}
export async function read8() {return await(getText(/* keep */).replaceAll("a", "x")).replaceAll("b", "x");}
