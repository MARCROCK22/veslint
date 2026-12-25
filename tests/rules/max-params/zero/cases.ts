function a() {}
function b(this: void) {}
function c(this: Window) {}
const d = x => x;
const e = async x => x;
const f = (x) => x;
type G = (x: number) => void;
class H { set value(x: number) {} constructor(x: number) {} }
