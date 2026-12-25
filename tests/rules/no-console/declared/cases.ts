const console = require('x');
declare function require(x: string): any;
console.log('x');
function inner() { console.log('x'); }
export {};
