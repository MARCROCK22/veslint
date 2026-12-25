// import-x/namespace with `allowComputed`.
import * as ns from '../lib/esm.mjs';

const key = 'value';
console.log(ns[key], ns['missing'], ns.deep[key].more, ns.missing[key], ns.missing);
const { [key]: any, deep: { [key]: other, missing } } = ns;
console.log(any, other, missing);
