declare const value: any;
declare const values: any[];
declare const record: Record<string, any>;
declare const unknownValue: unknown;
declare const count: number;
declare const big: bigint;
declare let target: any;
declare let total: number;

// Every operator the rule looks at.
export const arithmetic = [value - 1, value * 1, value / 1, value % 1, value ** 1, 1 - value, 2 ** value];
export const bitwise = [value & 1, value | 1, value ^ 1, value << 1, value >> 1, value >>> 1, ~value];
export const comparisons = [value < 1, value <= 1, value > 1, value >= 1, 1 < value];
export const both = [value - value, values[0] * record.missing];

// Those it leaves alone.
export const free = [value + 1, value == 1, value === 1, value != 1, value !== 1, value && 1, value || 1, value ?? 1];
export const words = ['key' in value, value instanceof Date, typeof value, !value, +value, void value];

// Assignments.
target -= 1;
target *= value;
target /= 1;
target %= 1;
target **= 1;
target &= 1;
target |= 1;
target ^= 1;
target <<= 1;
target >>= 1;
target >>>= 1;
target += 1;
target = value;
target &&= value;
target ||= value;
target ??= value;
total -= value;
total *= values.length;
record.missing -= 1;
values[0]++;

// Unary and update expressions.
target++;
++target;
target--;
--record['key'];
export const signs = [-value, -(value), ~(value as any), -count, ~count, -big];

// Types that hide an any.
function generic<T extends any, U extends number, V>(t: T, u: U, v: V) {
  return [-(t as any), u - 1, (v as any) * 2, (t as unknown as number) - 1];
}
class Box<T = any> {
  value!: T;
  #secret: any;
  minus() {
    return this.#secret - (this.value as number);
  }
}
export const boxed = new Box().value - new Box<number>().value;
export const call = JSON.parse('1') - (JSON.parse('2') as number);
export const awaited = async (p: Promise<any>) => (await p) * 2;
export const union = (x: any | number, y: number | undefined) => x - y!;
export const nested = ((value - 1) * 2) / (count - value);
export const optional = (o?: { a: any }) => o?.a - 1;
export const tagged = -String.raw`1`;
export const sequence = (1, value) - (value, 1);
export const conditional = (count > 1 ? value : 1) * (count > 1 ? 2 : 1);
export const template = `${value - 1}`;

// What does not resolve is an error type.
export const missing = [notDeclared - 1, -notDeclared, notDeclared.property * 2, ~notDeclared()];
notDeclared++;
notDeclared -= value;
import { something } from './missing-module';
export const imported = something - 1;
export const unknownOperand = (unknownValue as number) - 1;
/* a comment */ target /* b */ -= /* c */ value /* d */;
export const parenthesized = (/* é */ value) - ((value));
export { generic };
