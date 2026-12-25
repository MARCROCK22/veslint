<script lang="ts">
  // The statements of a script are in its SvelteScriptElement, not in the Program.
  A: 'a string';
  B: `a template`;
  C: f();
  function f() {
    D: 'use strict';
    return 1;
  }
  $: 'reactive';
</script>
<p>{f()}</p>
