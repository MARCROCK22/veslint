declare const App: any;
declare const foo: any;
export const a = <App foo={ foo } bar={foo} {...foo } { ...foo}>{ foo }</App>;
export const b = <App foo={
  foo
} bar={ /* a */ foo /* b */ } baz={ { a: 1 } } />;
export const c = <App a={{ x: 1 }} b={ [1] } c={[1] } d={ `x` } e={	'y'	} f={ /* a */foo} g={foo/* b */ }>
  {foo}{ foo }{
    foo
  }{ { a: 1 } }{ {
    a: 1,
  } }{ /* only */ }{/* only */}{}{ }
  {
    /* only */
  }
  {foo // c
  }
  { // d
    foo }
  {...foo}{ ...foo }
</App>;
export const d = <App {
  ...foo} { ...foo // e
  } é={ '𝒜' } g=<App /> h={<App a={ 1 } />} />;
export const e = <>{ foo }{foo}</>;
export const f = <App x={{}} y={ {} } z={{ ...{} }} w={ {
  a: 1
}}/>;
