declare const React: any, pure: any, ns: any, other: any;

@pure
export class A extends React.Component {}
@ns.pure
export class B extends React.Component {}
@other
export class C extends React.Component {}
@pure()
export class D extends React.Component {}
