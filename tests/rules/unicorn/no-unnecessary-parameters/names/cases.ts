/* Names that are only identifiers in sloppy code. */
export {};

// names with a meaning of their own
{ function outer() { const await = 1; async function format(value) { return value; } format(await); format(await); } outer(); }
{ function outer() { const yield = 1; function * format(value) { return value; } format(yield); format(yield); } outer(); }
{ function outer() { function package() {} function format(value) { "use strict"; return value; } format(package); format(package); } outer(); }
{ function outer() { const arguments = 1; function format(arguments) { return arguments; } return [format(arguments), format(arguments)]; } outer(); }
{ function outer() { const arguments = 1; function format({value: arguments}) { return arguments; } return [format({value: arguments}), format({value: arguments})]; } outer(); }
{ function outer() { function format(value) { var arguments; return arguments[0]; } return [format(1), format(1)]; } outer(); }
{ function outer() { function format(value) { var arguments; return (() => arguments[0])(); } return [format(1), format(1)]; } outer(); }
{ function outer() { function format(value) { var arguments = arguments; return arguments[0]; } return [format(1), format(1)]; } outer(); }
{ function outer() { function format(value) { var arguments = arguments; return (() => arguments[0])(); } return [format(1), format(1)]; } outer(); }
{ function outer() { function format(first, let = first) { return let; } return [format(1), format(2)]; } outer(); }
{ function outer() { function format(first, let = first) { let++; return let; } return [format(1), format(2)]; } outer(); }
