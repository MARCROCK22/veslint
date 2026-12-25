<script lang="ts">
  'use strict';
  // A prop: svelte-eslint-parser writes a declaration before the script, whose string is then no directive.
  export let value = 1;
</script>
<p>{value}</p>
