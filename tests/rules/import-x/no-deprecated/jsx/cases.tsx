// import-x/no-deprecated in JSX.
import { Klass, deep } from '../lib/esm.mjs';

export const a = <Klass prop={Klass}>{deep.inner}</Klass>;
export const b = <deep.inner />;
