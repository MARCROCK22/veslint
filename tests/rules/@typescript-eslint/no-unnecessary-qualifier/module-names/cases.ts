// The names of a namespace declaration are no access of a namespace.
namespace A.B {}
namespace A.B.C {
  export type T = number;
  export type U = A.B.C.T;
  export type V = C.T;
  export namespace A.B.C {
    export type W = C.T;
  }
}
namespace D {
  export namespace E.F.G {
    export const x = 1;
    export const y = F.G.x;
    export const z = D.E.F.G.x;
  }
  export namespace D.E {}
}
declare module M.N.O {
  type P = M.N.O.Q;
  type Q = N.O.P;
}
