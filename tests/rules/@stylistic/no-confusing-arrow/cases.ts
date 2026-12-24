declare const x: any, y: any
const a = (p: any) => p ? 1 : 2
const b = p => p ? 1 : 2
const c = p => (p ? 1 : 2)
const d = (p) => (p ? 1 : 2)
const e = () => x ? 1 : 2
const f = (p, q) => p ? 1 : 2
const g = ({ p }) => p ? 1 : 2
const h = ([p]) => p ? 1 : 2
const i = (...p) => p ? 1 : 2
const j = (p = 1) => p ? 1 : 2
const k = p => { return p ? 1 : 2 }
const l = async p => p ? 1 : 2
const m = async (p) => p ? 1 : 2
const n = <T,>(p: T) => p ? 1 : 2
const o = (p?: string) => p ? 1 : 2
const q = p => q => p ? 1 : 2
const r = p => p ? q => q ? 1 : 2 : 3
const s = p => (p ? 1 : 2) as number
const t = p => p ? 1 : 2 as number
const u = p => /* c */ p ? 1 : 2 /* d */
const v = p => ((p ? 1 : 2))
const w = p =>
  p
    ? 1
    : 2
const z = p => (p ? 1 : 2)!
const ñ = 𝒳 => 𝒳 ? 'é' : '𝒳'
const typed = (p: string): number => p ? 1 : 2
x((p) => p ? 1 : 2, p => p ? 1 : 2)
const cond = x ? (p) => p ? 1 : 2 : y
const thisParam = function (this: any) { return x ? 1 : 2 }
