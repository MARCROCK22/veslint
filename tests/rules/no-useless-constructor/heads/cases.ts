// The report ends at the parenthesis of the parameters.
export class Space { constructor () {} }
export class Comment { constructor /* ( */ () {} }
export class Line {
  constructor
  () {}
}
export class Quoted { 'constructor' () {} }
export class Accessible { public constructor () {} }
export class TypeParameters { constructor<T> () {} }
export class Defaults { constructor<T = (a: number) => void>() {} }
