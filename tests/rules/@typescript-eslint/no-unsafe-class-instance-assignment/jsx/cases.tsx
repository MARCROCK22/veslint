// Expressions of JSX, in a project that is not strict.
class User {
  name = '';
}
interface Named {
  name: string;
}
declare global {
  namespace JSX {
    interface Element {}
    interface ElementChildrenAttribute { children: {} }
    interface IntrinsicElements { div: { user?: User; children?: unknown } }
  }
}
declare const named: Named;
declare const user: User;
declare function Card(props: { user: User; users?: User[]; render?: () => User; children?: User | User[] }): JSX.Element;

export const attribute = <Card user={{ name: 'a' }} />;
export const attributeName = <Card user={named} users={[named, user]} render={() => named} />;
export const child = <Card user={user}>{named}</Card>;
export const children = <Card user={user}>{named}{user}{{ name: 'b' }}</Card>;
export const intrinsic = <div user={named}>{/* empty */}{named}</div>;
export const spread = <Card {...{ user: named }} />;
export const nothing: User = null;
export const undefinedUser: User = undefined;
export const conditional = <Card user={named ? named : { name: 'c' }} />;
