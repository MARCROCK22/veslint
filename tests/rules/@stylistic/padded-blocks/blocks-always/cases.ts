declare const a: any
function f1() {
  a()
}
function f2() {

  a()

}
function f3() {


  a()


}
function f4() {}
function f5() {
}
function f6() {

}
function f7() { a() }
function f8() { // comment

  a()

  // comment
}
function f9() {
  // comment

  a()
  /* comment */

}
function f10() {

  // comment
  a() // trailing

  /* one
  two */

}
function f11() { /* x */ a()

}
function f12() { a() // x
}
if (a) {

  a()
} else {
  a()

}
{

  a()
}
{ a() }
switch (a) {
  case 1:
    a()
}
switch (a) {

  case 1:
    a()

}
switch (a) {}
switch (a) {

}
switch (a) { case 1: a() }
switch ({ b: 1 }.b) {
  // comment

  case 1: {

    a()
  }
}
switch ((a)) {

  default: }
class K1 {
  x = 1
}
class K2 {

  x = 1

}
class K3 {}
class K4 {

}
class K5 { x = 1 }
class K6 extends (class {}) implements I {
  static {
    a()
  }

  static {

    a()

  }

  m() {

  }

  n() {
    return 1

  }
}
const ce = class {

  // comment
  x = 1
}
interface I {

  a?: 1

}
type T = {

  a: 1

}
namespace N {

  a()

}
enum E {

  A,

}
const arrow = () => {

  a()
}
const obj = {

  m() {

    a()
  },

}
try {

  a()
} catch {
  a()

} finally {

  a()

}
do {

  a()
} while (a)
const ñ = () => { 
  
  a('𝒳')
	
}
