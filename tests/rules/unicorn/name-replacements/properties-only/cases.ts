const errCb = 1;
const object = { err: 1, errCb };
object.err = 2;
class Btn { err = 1; constructor(private pwd: string, public num = 1, el = 1) {} #cb() {} }
function cb(msg: number) { return msg; }
export { cb, Btn };
