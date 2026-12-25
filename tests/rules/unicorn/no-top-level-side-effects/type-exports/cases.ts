import {type Foo, type Bar} from '../type-exports-named/cases';
import type Default from '../type-exports-named/cases';
interface Local {}
type Alias = 1;
export type {Foo};
export {type Bar};
export {Alias, Local, Default};
export interface Exported {}
export type Other = 1;
export declare const declared: number;
export declare function f(): void;
export default Local;
globalThis.a = 1;
