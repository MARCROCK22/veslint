declare function run(...values: unknown[]): void;
{ }
{

}
if (Math.random() > 0.5) { } else { }
for (;;) {	}
function first() { }
const second = () => { };
const third = function () {  };
class Fourth { }
class Fifth extends Fourth { method() { } get value() { return { }; } set value(value) { } }
const sixth = class { static { } };
class Seventh { static {
} static /* { */ { } static { /* a */ } static // {
{ } }
abstract class Eighth { abstract method(): { }; accessor value = { }; }
run({ }, { } as { }, { } satisfies { }, <{ }>{ }, ({ }), [{ }], { value: { } }, { ...{ } });
try { } catch { } finally { }
switch (1) { }
switch (1 as number) { case 1: { } default: { } }
interface Ninth { }
type Tenth = { };
enum Eleventh { }
namespace Twelfth { }
declare module 'thirteenth' { }
const { } = { };
const [{ } = { }] = [{ }];
import { } from './cases';
export { };
label: { }
while (false) { ; }
{ /* a */ }
{ // a
}
run(`${{ }}`, `${(() => { })()} { }`);
function assertion(value: unknown, { }: { } = { }): asserts value is { } { }
@decorator({ }) class Fourteenth { }
declare function decorator(options: object): ClassDecorator;
export { first, second, third, sixth, Fifth, Seventh, Eighth, Fourteenth, assertion };
export type { Ninth, Tenth };
export { Eleventh, Twelfth };
