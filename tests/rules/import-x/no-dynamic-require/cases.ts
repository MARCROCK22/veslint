// import-x/no-dynamic-require: require() of a literal.
declare function require(...names: unknown[]): any;
const name = 'a';
require(name);
require('a' + name);
require(`a/${name}`);
require(`a`);
require('a', name);
require();
require(...[name]);
import(name);
export {};
