<script module lang="ts">
  import moduleValue from './a';
  export { moduleValue };
</script>
<script lang="ts">
  // An exported name is a prop, which its parent component writes.
  import { a, b as renamed } from './a';
  import * as all from './b';
  import type { T } from './c';
  export { a, renamed as other, all };
  export { a as again };
  export type { T };
  export { elsewhere } from './d';
  a.member = 1;
  all.member = 1;
  a = 2;
</script>
<p>{a}{moduleValue}</p>
