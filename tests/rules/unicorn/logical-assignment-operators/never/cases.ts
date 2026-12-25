declare let a: any, b: any, c: any;
declare const box: any;
a ||= b;
a ??= b || c;
a &&= b;
box.x ||= b;
a ||= /* keep */ b;
if (!a) a = b;
a = a || b;
