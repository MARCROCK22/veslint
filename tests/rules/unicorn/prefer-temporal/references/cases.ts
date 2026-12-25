declare const value: any;
value instanceof Date;
class Clock extends Date {}
const Alias = Date;
const {now} = Date;
const {UTC: utc, ...others} = Date;
const {['parse']: parse = String} = Date;
const {global = Date} = value;
let assigned: any;
assigned = Date;
({Date: assigned} = {Date});
use(Date);
use([Date], {Date}, {key: Date});
Date.prototype;
Date.name;
Date['prototype'];
globalThis.Date;
globalThis.Date.prototype;
new Date();
Date();
Date.now();
typeof Date;
typeof Date === 'undefined';
globalThis?.Date;
(globalThis?.Date).prototype;
globalThis?.Date.prototype;
globalThis?.Date?.prototype;
new (globalThis?.Date as any)();
(globalThis?.Date)();
let typed: Date = value;
let constructorType: typeof Date = value;
(Date as any);
Date!;
<any>Date;
value ? Date : null;
Date.foo = 1;
export {Clock, Alias, now, utc, others, parse, global, typed, constructorType};
function use(...values: unknown[]): void {}
function shadow(Date: any) { return Date; }
