// Reported.
function NaN() {}
const Infinity = 1;
function f(undefined: number) {}
try {
} catch (eval) {}
let undefined2 = 1;
class globalThis {}
const g = function arguments() {};
const h = (NaN: number) => NaN;

// Not reported.
var undefined;
const k = 1;

// The declaration of a loop.
for (const NaN of [1]) {}
for (let Infinity in {}) {}
for (const { eval, a: [arguments] } of [] as any[]) {}
for (var undefined of [1]) {}
for (const l of [NaN]) {}
