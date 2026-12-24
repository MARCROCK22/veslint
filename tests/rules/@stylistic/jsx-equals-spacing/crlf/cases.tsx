declare const App: any;
export const a = <App foo = "a" bar= {1} baz ="b" qux="c" open {...{}} />;
declare const Es: any;
export const es1 = <Es a = "x" b= "x" c ="x" d="x" e = {1} f
  =
  "x" g /* a */ = /* b */ "x" h/* a */=/* b */"x" i {...{}} xml:lang = "x" é = "𝒜" k	=	"x" />;
export const es2 = <Es<string> a = <Es /> b=<Es b= {2}></Es> c // comment
  = "x" />;
