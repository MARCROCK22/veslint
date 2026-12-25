<script lang="ts">
  ('use strict');
  // The statements of a script are in its SvelteScriptElement, not in the Program.
  const value = (1);
  ('a string');
  function f() {
    ('use strict');
    return value;
  }
</script>
<p>{f()}</p>
