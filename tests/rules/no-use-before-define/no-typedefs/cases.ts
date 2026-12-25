// Variables used before their declaration, in the same scope and from an inner one.
alpha;
var alpha = 1;
let beta = 2;
beta;
function readsLater() {
  return gamma + delta;
}
const gamma = 3;
let delta = 4;
{
  epsilon;
  let epsilon = 5;
}

// In the initializer of the variable itself.
var selfInit = selfInit;
const [arrayDefault = arrayDefault] = [];
const { objectDefault = objectDefault } = {} as { objectDefault?: number };
const { renamed: renamedTarget = renamedTarget } = {} as { renamed?: number };
for (var forIn in forIn) {
}
for (const forOf of forOf) {
}
function parameterDefault(first = first, second = third, third = 1) {
  return [first, second, third];
}
const later = (value = laterValue) => value;
const laterValue = 1;
const viaFunction = () => viaFunction;
const viaParens = (viaParens);
let annotated: typeof annotated = 1;
const typedSelf: number = typedSelf;

// Functions and classes.
hoisted();
function hoisted() {}
new Before();
class Before {}
function makesLater() {
  return new After();
}
class After {}
const OuterUse = () => InnerLater;
class InnerLater {}
@decorate(Decorated)
class Decorated {}
@decorate(ExportedDecorated)
export class ExportedDecorated {}
export @decorate(ExportedAfter) class ExportedAfter {}
@decorate(NotTheClass)
class Other {}
const NotTheClass = 1;
declare function decorate(value: unknown): <T>(target: T) => T;
const expression = class Named {
  method() {
    return Named;
  }
};

// Enums.
Same.a;
enum Same {
  a,
}
function readsEnum() {
  return Later.b;
}
enum Later {
  b,
}
enum SelfReference {
  x = 1,
  y = x,
  z = SelfReference.x,
}

// Types: references, `typeof` and type queries in annotations.
let typed: LaterType;
type LaterType = string;
interface UsesLater {
  value: AlsoLater;
}
interface AlsoLater {}
type Query = typeof queried;
const queried = 1;
type QueryMember = typeof queriedObject.member;
const queriedObject = { member: 1 };
function generic<T extends Constraint>(value: T): T {
  return value;
}
interface Constraint {}
let asserted = 1 as unknown as AssertedType;
type AssertedType = number;

// Function types: a parameter's type that names a later value.
type Callback = (value: typeof callbackValue) => void;
const callbackValue = 1;

// Named exports.
export { exported };
const exported = 1;
export { renamedExport as other };
const renamedExport = 1;
export { undeclaredName };
export type { LaterExportType };
type LaterExportType = number;
export default defaultLater;
const defaultLater = 1;

// Namespaces and declared things.
namespace Space {
  export const inner = later2;
  const later2 = 1;
}
Space.inner;
declare const declared: number;
declared;

// Labels, properties and keys are not references.
const object = { key: 1, [computedKey]: 2 };
const computedKey = 'k';
object.key;

// Class members.
class Members {
  field = memberLater;
  static staticField = staticLater;
  method() {
    return methodLater;
  }
}
const memberLater = 1;
const staticLater = 1;
const methodLater = 1;
new Members();

// Closures.
function outer() {
  inner();
  function inner() {}
  return innerArrow;
  const innerArrow = () => 1;
}
outer();

// What ESLint's own rule does in another way: the execution context, and the references of types.
namespace Contexts {
  export const viaIife = (() => viaIifeLater)();
  const viaIifeLater = 1;
  (function () { inFunctionIife; })();
  let inFunctionIife = 1;
  (async () => inAsync)();
  const inAsync = 1;
  (function* () { inGenerator; })();
  const inGenerator = 1;
  ((() => inParens))();
  const inParens = 1;
  ((() => inAssertion) as any)();
  const inAssertion = 1;
  (() => inOptional)?.();
  const inOptional = 1;
  new (function () { inNew; } as any)();
  const inNew = 1;
  (() => { (() => nestedIife)(); return () => nestedArrow; })();
  const nestedIife = 1, nestedArrow = 1;
  const selfIife = (() => selfIife)();
  const selfArrow = () => selfArrow;
  const selfNested = [(() => selfNested), (() => selfNested)()];
  const { defaulted = (() => defaulted)() } = {} as any;
  for (const looped of (() => looped as any)()) {}
  class StaticUse {
    static self = StaticUse;
    static later = LaterClass;
    static arrow = () => LaterClass;
    instance = LaterClass;
    static { LaterClass; StaticUse; (() => LaterClass)(); () => LaterClass; function inner() { LaterClass; } }
    static accessor acc = LaterClass;
    accessor own = StaticUse;
    [LaterClass.name]() { return LaterClass; }
    [StaticUse.name] = 1;
    static [StaticUse.name] = StaticUse;
    @dec(StaticUse) method(@dec(StaticUse) a = StaticUse) {}
  }
  class LaterClass extends StaticUse {}
  class SelfExtends extends (SelfExtends as any) {}
  class GenericExtends extends StaticUse implements LaterInterface, LaterSpace.Inner {}
  const viaExpression = class extends viaExpression {};
  const viaStatic = class { static a = viaStatic; b = viaStatic; static { viaStatic; } };
  declare function dec(...args: unknown[]): any;
  interface LaterInterface extends AfterInterface, LaterSpace.Inner { a: typeof laterValue; b: LaterInterface; c: LaterSpace.Inner; d: typeof LaterSpace.value }
  interface AfterInterface {}
  namespace LaterSpace { export interface Inner {} export const value = 1; export namespace Deep { export const deeper = 1; } }
  const laterValue = LaterEnum.a;
  const qualified = LaterEnum2.a.toString();
  enum LaterEnum { a, b = a, c = LaterEnum.b, d = LaterEnum2.a, 'e f' = laterNumber }
  enum LaterEnum2 { a }
  declare const enum LaterEnum3 { a = laterNumber2 }
  const laterNumber = 1, laterNumber2 = 2;
  import alias = AliasSpace.Inner;
  import aliasDeep = AliasSpace.Deep.Inner;
  export type UsesAlias = alias | aliasDeep;
  namespace AliasSpace { export type Inner = 1; export namespace Deep { export type Inner = 2; } }
  let asType: LaterType, asQuery: typeof laterQuery, asImport: import('./x').X;
  asType = <LaterType>1 as LaterType satisfies LaterType;
  const instantiated = LaterClass2<LaterType>;
  class LaterClass2<T> { a?: T }
  type LaterType = 1;
  const laterQuery = { a: 1 };
  type KeyOf = keyof typeof laterKeys; const laterKeys = {};
  type Mapped = { [K in LaterKeys]: K }; type LaterKeys = 'a';
  type Computed = { [laterSymbol]: 1 }; declare const laterSymbol: unique symbol;
  type Conditional = LaterType2 extends infer X ? X : LaterType2; type LaterType2 = 1;
  type Predicate = (a: any) => a is LaterType3; type LaterType3 = 1;
  type Template = `${LaterType3}${LaterType4}`; type LaterType4 = 1;
  function assertsLater(a: any): asserts a is LaterType5 {} type LaterType5 = 1;
  function thisLater(this: LaterType6, a = laterDefault, b = a, c = d, d = c) {} type LaterType6 = 1; const laterDefault = 1;
  laterAssigned = 1; laterAssigned++; ({ laterAssigned } = { laterAssigned }); let laterAssigned;
  for (laterLoop in {}) {} let laterLoop;
  laterTagged`${laterTagged}`; const laterTagged = String.raw;
  typeof laterTypeof; const laterTypeof = 1;
  laterLabel: { break laterLabel; } const laterLabel = 1;
  const shorthand = { laterShorthand, laterMethod() { return laterShorthand; } }; const laterShorthand = 1;
  switch (laterCase) { case laterCase: const laterCase = 1; }
  try { laterVar; } catch (error) { error; laterVar; var laterVar = 1; }
  if (1) { laterBlock(); function laterBlock() {} } laterBlock();
  { twice; } var twice = 1; var twice = 2;
  merged(); function merged() {} namespace merged { export const a = 1; }
  overload(1); function overload(a: number): void; function overload(a: any) {} declare function declaredLater(): void;
  afterDeclared(); declare function afterDeclared(): void;
}
Contexts.viaIife;
fromImport; import fromImport, { named as renamedImport } from './y'; renamedImport;
import required = require('./z'); required; laterRequired; import laterRequired = require('./z');
export { LocalLater as default2, type LocalType, fromImport as 'a b' }; class LocalLater {} type LocalType = 1;
