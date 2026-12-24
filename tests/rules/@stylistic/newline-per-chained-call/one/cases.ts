declare const a: any, _: any, $: any
a.b().c().d()
a.b().c().d().e()
a.b().c()
a.b()
  .c().d()
a.b()
  .c()
  .d().e()
a.b.c.d().e().f()
a.b().c.d().e()
a.b()['c']().d()['e']()
a.b()[c]().d().e()
a?.b()?.c()?.d()?.e()
a.b()?.['c']().d()
a.b()!.c()!.d()!.e()
;(a.b().c() as any).d().e()
a().b().c().d()
a()()().b()
_.chain({}).map(x => x).filter(x => x).value()
$('#x').addClass('y').removeClass('z').show()
a
  .b().c().d()
a.
  b().c().d().e()
a.b({
  x: 1,
}).c().d({
  y: 2,
}).e()
a.b() /* c */ .c() /* d */ .d() // e
a.b().c().d().e
class K { #p: any; m() { return a.b().c().#p().d() } }
new a.B().c().d().e()
const t = `${a.b().c().d()}`
a.b<string>().c<number>().d<1>().e()
a.ñ().é().𝒳().ß()
a.b().c()[`d`]().e()
a.b().c()[0]().e()
a.b().c()
[0]().e()
a.b().c()['a very long property name that goes over the limit of the message text']()
a.b(a.b().c().d()).c().d()
a.b().c()[a
  .b]().d()
this.a.b().c().d()
import('x').then().then().then()
a.b``.c().d``.e()
