<script lang="ts">
  'use strict';
  'another';
  // A prop: svelte-eslint-parser writes a declaration before the script, whose string is then no directive.
  export let value = 1;
  'late';
  function f() {
    'use strict';
    return value;
  }
</script>
<p>{f()}</p>
