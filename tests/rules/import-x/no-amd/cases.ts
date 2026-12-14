// import-x/no-amd: no require([...], f) nor define([...], f) at the top of a module.
declare const require: any, define: any;
require(['a'], () => {});
define(['b'], function () {});
define(['c']);
define('name', ['d'], () => {});
define([], 1);
if (define) { require(['e'], 1); }
class A { static { define(['f'], 1); } }
export function g() { require(['h'], () => {}); }
export { A };
