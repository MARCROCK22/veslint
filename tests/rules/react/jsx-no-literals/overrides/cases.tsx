import { Nav, Trans as T2, Link as Anchor, Link } from 'ui';

const { T: T3 } = require('ui').parts;
export const a = <T3>text <b>{'nested'}</b></T3>;
export const b = <Anchor>a</Anchor>;
export const c = <Link href="a">b {'c'}</Link>;
export const d = <Nav.Item title="a">b<i title="c">d</i></Nav.Item>;
export const e = <T3 title="a">text</T3>;
export const f = <T2>text</T2>;
export const g = <b title="a">text {`b`}</b>;
