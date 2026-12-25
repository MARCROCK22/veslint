declare const a: any;
a()
console.log('x');
/a/.test(a)
console.log('x');
+a;
a()
console.log('x');
-a;
a()
console.log('x');
--a;
a();
console.log('x');
/a/.test(a);
if (a) { console.log('x') }
[1].map(String);
{
  a
  console.log('x');
}
(a)();
{ a }
console.log('x');
(a)();
label: {
  console.log('x');
  [1].map(String);
}
switch (a) {
  case 1:
    console.log('x');
    (a)();
}
class Local {
  static {
    a()
    console.log('x');
    [1].map(String);
  }
}
namespace Space {
  a()
  console.log('x');
  [1].map(String);
}
a()
console.log('x');
<any>a;
a()
console.log('last')
