// Where the removal of a member starts and ends.
class Lines {
  a = 1;

  // apart

  // of the member
  /* of the member */
  #b = 1; // on its line

  /** docs */
  #c = 1;
  // of the next
  d = 1;
  /* before */ #e = 1;
  #f = 1; /* after */
  #g = 1; /* after */ h = 1;
  i = 1; #j = 1;
  k = 1; #l = 1; m = 1;
  n = 1; #o = 1; // on the line of two
  /* a */ #p = 1; /* b */ /* c
  */ q = 1;
  #r = {
    a: 1,
  }; s = 1;
  t = 1; #u = {
    a: 1,
  };
  v = 1; // of v
  #w() {
  }
  x = 1; /* of x
  and more */ #y = 1;
  #last = 1;
  // at the end
}
class OneLine { #a = 1; }
class OneLine2 { #a = 1 }
class OneLine3 {#a = 1; b = 1; #c = 1;}
class OneLine4 { /* a */ #a = 1; /* b */ }
class OneLine5 { a = 1; /* a */ #b = 1; /* b */ c = 1; }
class First { #a = 1;
  b = 1;
}
class First2 { // of the brace
  #a = 1;
}
class Last {
  a = 1;
  #b = 1; }
class Last2 {
  a = 1;
  #b = 1 /* c */ }
class Semicolons {
  a = 1
  #b = 1
  ['c'] = 1
  d = 1
  #e = 1;
  *f() {}
  g = 1;
  #h = 1
  ['i'] = 1
  j
  #k
  in
  l = 1
  #m
  instanceof
  get
  #n() {}
  o() {}
  static
  #p() {}
  ['q']() {}
  r() {}
  #s = 1
  ['t'] = 1
  u = () => {}
  #v() {}
  ['w'] = 1;
  #x = 1;;
  y = 1;; #z = 1;;
}
class Decorated {
  @value #a = 1;
  @value
  #b() {}
  @value() /* a */ #c = 1;
  // d
  @value
  // e
  #d = 1;
}
declare const value: any;
class Typed { a: string
  #b: string
  ['c']: string
  d: { a: 1 }
  #e: string
  ['f']() {}
  #g(): void
  #g(a?: string) {}
  readonly #h = 1
  static readonly #i = 1;
  [k: string]: any
  #j = 1
  ['l'] = 1 }
	class Tabs {
		#a = 1;
		b = 1;	#c = 1;
		'ñ😀' = 1; #ñ = 1; /* 😀 */
	}
