declare const a: any;

// Reported.
if (a == null) {}
if (null != a) {}
const b = (a) == (null);

// Not reported.
if (a === null) {}
if (a == undefined) {}

// The suggestions (10.17.0).
declare const o: any;
declare function call(): any;
const c1 = o.p != null;
const c2 = null == o?.p['q'][a];
const c3 = call() == null;
const c4 = o! == null;
const c5 = a == null && b;
const c6 = a == null || b;
const c7 = a != null || b;
const c8 = a == null + b;
call()
a == null && call()
call();
a != null || call()
if ((a) /* c */ == /* d */ (null)) {}
if (null == null) {}
function local(undefined: any) {
  return a == null;
}
