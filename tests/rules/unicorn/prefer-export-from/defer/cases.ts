// A deferred namespace has no `export … from` form.
import defer * as namespace from 'source';
import { value } from 'source';
export { namespace, value };
