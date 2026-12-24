/foo/.test('a')
;(/foo/).test('b')
;(/foo/.test('c'))
/foo/g['exec']('d')
;/foo/?.test('e')
;(/foo/g).source
const a = /foo/.source
const b = /foo/
const c = [/foo/.flags, /bar/u.test('x')]
const d = /foo/!.test('f')
const e = (/foo/ as RegExp).test('g')
const f = 'x'.replace(/foo/, 'y')
const g = x[/foo/ as any]
const h = /* c */ /ñ𝒳/u /* d */ .test('h')
declare const x: any
const i = `${/foo/.test('i')}`
const j = ((/foo/)).test('j')
const k = /foo/
  .test('k')
const l = /[/]\/(a)/.exec('l')?.[0]
const m = x(/foo/.test('m'))
new (/foo/.constructor as any)()
'x'.source
