import type Named = require('./named');
import Value = require('./named');
import type Star = require('star-module');
declare module './named' { interface Named {} interface Value {} }
declare module 'star-module' { interface Star {} type Named = 1; const Value: number; }
function inner() {
  const Named = 1;
  const Value = 2;
  type Star = 3;
  return [Named, Value] as [Star, Star] | number[];
}
function others(Named: string) {
  interface Value {}
  class Star {}
  return [Named, Star] as Value;
}
export { inner, others };
