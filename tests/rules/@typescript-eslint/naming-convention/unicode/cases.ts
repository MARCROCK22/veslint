// naming-convention: the formats with letters that are not ASCII.
const émile = 1;
const Émile = 1;
const ñandú = 1;
const Ñandú = 1;
const ßeta = 1;
const ǅungla = 1;
const ǆungla = 1;
const Ǆungla = 1;
const ωmega = 1;
const Ωmega = 1;
const 日本 = 1;
const ªx = 1;
const ſtar = 1;
const ıter = 1;
const İstanbul = 1;
const ŉame = 1;
const ǰay = 1;
const 𐐨deseret = 1;
const 𐐀deseret = 1;

function fooBar() {}
function fooBAR() {}
function éÉé() {}
function éÉÉ() {}
function aßB() {}
function aǅb() {}
function aΣb() {}
function aσΣσ() {}
function a1B() {}
function aʰB() {}
function a𐐀B() {}
function Éé() {}

class Élan {}
class élan {}
class Ωmega2 {}
class ωmega2 {}
class ǅClass {}
class Ǆlass {}
class ſClass {}
class 日本語Class {}
class İClass {}
class ıClass {}

interface ÉlanVital {}
interface ÉLan {}
interface Éé {}
interface ÉÉ {}
interface ΩΣ {}
interface Ωσ {}
interface ǅé {}

function snake_parameters(año_nuevo: number, Año_nuevo: number, straße_1: number, ǆ_x: number, ǅ_x: number, ος: number, οΣ: number, ισ: number, i̇x: number, İx: number, 日本_語: number, ſ_x: number, ǰ_x: number) {}

enum Members {
  AÑO,
  Año,
  STRASSE,
  STRAßE,
  ẞ_X,
  ΟΣ,
  Ος,
  Ǆ_X,
  ǅ_X,
  ŉ,
  İ,
  I,
  ı,
  日本,
  Ⅷ,
  ⅷ,
  ǰ,
}

type Ünïcode = 1;
type ünicode = 1;
type ÜNICODE_X = 1;
type ǅnicode = 1;

class Properties {
  éÉ = 1;
  ÉéÉ = 1;
  ééÉÉ = 1;
  ǅé = 1;
  ßÉ = 1;
}
export { émile, Émile, ñandú, Ñandú, ßeta, ǅungla, ǆungla, Ǆungla, ωmega, Ωmega, 日本, ªx, ſtar, ıter, İstanbul, ŉame, ǰay, 𐐨deseret, 𐐀deseret, fooBar, fooBAR, éÉé, éÉÉ, aßB, aǅb, aΣb, aσΣσ, a1B, aʰB, a𐐀B, Éé, Élan, élan, Ωmega2, ωmega2, ǅClass, Ǆlass, ſClass, 日本語Class, İClass, ıClass, ÉlanVital, ÉLan, ÉÉ, ΩΣ, Ωσ, ǅé, snake_parameters, Members, Ünïcode, ünicode, ÜNICODE_X, ǅnicode, Properties };

// Names with half of a surrogate pair.
export class Halves {
  '\ud83d_x' = 1;
  '\ude00AB' = 1;
  '\ud83d\ude00_x' = 1;
  '\ud83d' = 1;
  "a_\u{dc00}" = 1;
}
