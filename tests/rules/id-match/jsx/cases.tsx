import { X, z } from './components';
const x = 1, foo = {};
function Y({ x }: { x: string }) { return <div x={x} data-foo={foo} {...foo}>{x}</div>; }
const elements = [<X x="x" />, <Y x={x}>x</Y>, <foo></foo>, <z.X />, <z.foo.x />, <x:foo x:foo="" />, <this.x />, <></>, <X {...{ x, foo }} />];
