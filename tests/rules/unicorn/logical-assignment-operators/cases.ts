declare let a: any, b: any, c: any;
declare const box: any;
a = a || b;
a = a ?? b;
a = a && b;
a = a || b || c;
a = a || /* keep */ b;
a || (a = b);
a && (a = b);
a ?? (a = b);
box.x = box.x || b;
box.x || (box.x = b);
box.x.y || (box.x.y = b);
if (!a) a = b;
if (!a) {
  a = b;
}
(a) = (a) || b;
