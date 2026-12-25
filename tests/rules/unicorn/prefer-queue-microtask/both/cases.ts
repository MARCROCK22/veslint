declare const callback: () => void, args: any[], object: any;
process.nextTick(callback);
process.nextTick(callback, 1);
process.nextTick(...args);
process.nextTick();
process.nextTick(callback,);
(process).nextTick(callback);
(process.nextTick)(callback);
process.nextTick<[]>(callback);
process.nextTick?.(callback);
process?.nextTick(callback);
process['nextTick'](callback);
process!.nextTick(callback);
process/* a */.nextTick(callback);
process.nextTick(/* b */ callback);
new process.nextTick(callback);
process.nextTick`a`;
const tick = process.nextTick, bound = process.nextTick.bind(process);
object.process.nextTick(callback);
setImmediate(callback);
setImmediate(callback, 1);
setImmediate(callback as () => void);
setImmediate(null as any);
setImmediate(1);
setImmediate();
setImmediate?.(callback);
void setImmediate(callback);
const immediate = setImmediate(callback);
setImmediate(callback), callback();
setTimeout(callback, 0);
setTimeout(callback, (0),);
setTimeout(callback, 0 /* c */);
setTimeout(callback, 0, 1);
setTimeout(callback, 1);
setTimeout(callback, -0);
setTimeout(callback, 0 as number);
setTimeout('code', 0);
setTimeout((callback), 0);
setTimeout(...args, 0);
setTimeout(function (this: any) { this.a; }, 0);
setTimeout(function (this: any) { return class { b = 1; [this.c] = 2; }; }, 0);
setTimeout(function (this: any) { return class { b = this; }; }, 0);
setTimeout((function (this: any) { this.a; }) as any, 0);
setTimeout(() => {
  callback();
}, 0);
function named(this: any) {
  return this;
}
const alias = named as any;
setImmediate(named);
setImmediate(alias);
setTimeout(alias, 0);
const arrow = () => setTimeout(callback, 0);
const block = () => { setTimeout(callback, 0); };
function f(process: any, setImmediate: any) {
  process.nextTick(callback);
  setImmediate(callback);
}
