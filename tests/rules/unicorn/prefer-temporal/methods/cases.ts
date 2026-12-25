declare const date: Date;
declare const maybe: Date | undefined;
declare const mixed: Date | string;
declare const union: Date | Clock;
declare const anything: any;
class Clock extends Date { reset() { this.setTime(0); super.setTime(1); } }
interface Stamp { getTime(): number }
declare const stamp: Stamp;
declare const both: Date & {tag: string};
date.getTime();
date.getFullYear();
date.setMonth(1, 2);
date.toISOString();
date.toLocaleDateString('en');
date?.getTime();
date.getTime?.();
date['getTime']();
date.getTime;
date.unknown();
maybe?.getTime();
maybe!.getTime();
mixed.toString();
(mixed as Date).getTime();
union.getTime();
both.getTime();
new Clock().getTime();
new Date().getTime();
stamp.getTime();
anything.getTime();
[date].map(item => item.getTime());
function generic<T extends Date>(value: T): number { return value.getTime(); }
(date).getTime();
date.getTime().toString();
export {generic};
