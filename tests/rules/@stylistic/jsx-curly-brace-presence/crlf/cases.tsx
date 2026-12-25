declare const App: any;
declare const value: string;
export const a = <App foo={'bar'}>{'text'}</App>;
export const b = <App foo={`bar`}>{`text`}</App>;
export const c = <App foo={'it"s'} bar={"it's"} baz={'a\nb'}>{'a "quote"'}</App>;
export const d = <App foo={value}>{value}</App>;
export const e = <App>{' '}</App>;
export const f = <App>{'a '}{value}</App>;
export const g = <App>{'a'}{value}</App>;
export const h = <App>{<b />}</App>;
export const i = <App foo={<b />}>{/* why */ 'a'}</App>;
export const j = <App>{'a {b}'} {'&nbsp;'} {'/*'}</App>;
export const k = <App>a{' '}<b />{'c'}</App>;
export const l = <App foo={''} bar={' '} baz={' a '}>{''}</App>;
export const m = <App foo={1}>{1}</App>;
export const n = <>{`a ${value}`}{`a'b`}</>;
export const cb1 = <App a={'x'} b={"y"} c={`z`} d='w' e={`a${1}`} f={'it\'s'} g={'say "x"'} h={"it's \"y\""} />;
export const cb2 = <App>{'text'}{"text"}{`text`}{' '}{'  a  '}{'a\nb'}{'\u00e9'}{'{x}'}{'<b>'}{'a > b'}</App>;
export const cb3 = <App>
  {'a'}
  {/* comment */}
  {'b' /* why */}
  {'&nbsp;'} text &amp; more
  {`multi
  line`}
  {<App />}
  {<></>} text
  {'é 𝒜'}
  // text
  {'https://x'} {'//'} {'/* a */'}
</App>;
export const cb4 = <App a=<App /> b={<App />} c=<></> d={<></>} e={/* c */ 'x'} f={'x' as string} />;
export const cb5 = <App a="x &quot; y" b='x "y" z' c="it's" d="a\b" e='é' f="" g={''} h={' '} xml:lang={'en'} />;
export const cb6 = <App>one {two} three</App>;
export const cb7 = <App a="multi
  line" b='multi "x"
  line'>
  one
  two "x" 'y' `z`

  three
</App>;
export const cb8 = <><b>x</b>y &lt; {'z'}</>;
export const cb9 = <script>{'a'}</script>;
