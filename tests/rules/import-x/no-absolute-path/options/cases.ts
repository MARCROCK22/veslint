// Only CommonJS and AMD.
import a from '/absolute/a';
const b = require('/absolute/b');
define(['/absolute/c', './d'], () => {});
declare function require(name: string): unknown;
declare function define(names: string[], body: () => void): void;
export { a, b };
