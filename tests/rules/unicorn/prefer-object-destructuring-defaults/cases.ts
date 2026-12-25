interface Options {
  foo?: boolean;
  bar?: number;
  'x-y'?: string;
  1?: string;
}
declare const options: Options;
declare const defaults: Options;
declare const key: string;
declare function getDefault(): boolean;

export function reported() {
  const { foo, bar } = { foo: false, bar: 1, ...options };
  const { bar: ñandú, foo: second } = { foo: false as boolean, bar: (1), ...(options || defaults) };
  const {
    'x-y': xy,
    1: one,
  } = {
    'x-y': 'ñ 😀',
    '1': `x`,
    ...options!,
  };
  let { foo: third } = { foo: <boolean>false, ...(options as Options) }, { bar: fourth } = { bar: 2, ...options };
  third = !!fourth;
  const { foo: fifth } = { foo: (() => getDefault()) as unknown as boolean, ...options };
  const { bar: sixth } = { 'bar': 1, ...options };
  return [foo, bar, ñandú, second, xy, one, third, fourth, fifth, sixth];
}

export function comments() {
  const { foo, /* keep */ bar } = { foo: false, bar: 1, ...options };
  const { foo: second } = {
    // Keep this comment.
    foo: false,
    ...options,
  };
  return [foo, bar, second];
}

export function notReported() {
  const { foo, bar } = { foo: false, bar: 1 };
  const { foo: a } = { foo: false, bar: 1, ...options };
  const { foo: b }: Options = { foo: false, ...options };
  const { [key]: c } = { foo: false, ...options };
  const { foo: d } = { [key]: false, ...options };
  const { foo: e = true } = { foo: false, ...options };
  const { foo: f, ...rest } = { foo: false, bar: 1, ...options };
  const { foo: g } = { foo: getDefault(), ...options };
  const { foo: h } = { foo: defaults.foo, ...options };
  const { foo: i } = { foo: !key, ...options };
  const { foo: j } = { foo: false, foo: true, ...options };
  const { foo: k } = { foo: false, ...options, bar: 1 };
  const { foo: l } = { foo() {}, ...(options as {}) };
  const { foo: m } = { get foo() { return true; }, ...options };
  const { toString } = { toString: 'x', ...options };
  const { foo: n } = { ...options, foo: false };
  const {} = { ...options };
  const { foo: o } = { foo: false, ...{ ...options, a: getDefault() } };
  return [foo, bar, a, b, c, d, e, f, rest, g, h, i, j, k, l, m, toString, n, o];
}

export function own() {
  const { foo, bar } = { foo: false, bar: () => foo, ...options };
  const { foo: q } = { foo: () => 1 as typeof q, ...options } as never;
  const { foo: r } = { foo: () => r, ...options };
  return [foo, bar, q, r];
}

export function loop() {
  for (let { bar } = { bar: 0, ...options }; bar! < 2; bar!++) {
    getDefault();
  }
}
