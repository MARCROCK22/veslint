/* global console */
declare global { var console: any; }
console.log('x');
namespace Inner { export const console: any = 1; console.log('x'); }
console.log('x');
export {};
