// The report goes from the first statement to the last one.
import type { Type } from './cases';
declare function dec(target: any, context: any): any;

@dec export class First {}
export abstract class Second<T> {
  inner = class {};
}
declare class Ambient {}
namespace Space {
  export class Inside {}
}
export const expression = class Named extends First {};
export default class {}
export interface NotAClass {}
export type { Type };
// The end.
