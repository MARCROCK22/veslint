<script module lang="ts">
  (() => { const text = 'ñ'; })();
</script>

<script lang="ts">
  (function () { const text = '😀'; function inner() { return text; } inner(); })();
  (function () { () => this; })();
</script>

<button onclick={() => { (() => { const a = 1; })(); }}>😀 {(() => { return 1; })()}</button>
