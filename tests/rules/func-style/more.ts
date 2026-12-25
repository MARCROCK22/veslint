export default function named() {}
const inDefault = () => new.target;
label: function labelled() {}
const superArrow = { m() { const a = () => super.toString; const b = () => ({ [super.x]: 1 }); const c = () => { class A { x = this; } }; const d = () => ({ get x() { return this; } }); } };
type F = typeof superArrow; const typeOnly = (this_: typeof this) => {}; const thisParameter = function (this: any) {};
