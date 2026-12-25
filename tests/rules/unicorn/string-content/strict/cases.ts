// A fix must not make, or unmake, a directive.
'use loose';
'use strict';
('use loose');
export function f() {
  'use loose';
  "use loose" as string;
  const a = 'use loose';
  return a;
}
export const g = () => { 'use loose'; };
if (f()) { 'use loose'; }
export class A { static { 'use loose'; } }
