<script lang="ts">
  'use strict';
  // The statements of a script are in its SvelteScriptElement, not in the Program.
  function f() {
    'use strict';
    return 1;
  }
</script>
<p>{f()}</p>
