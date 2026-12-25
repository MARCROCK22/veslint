<script module lang="ts">
  globalThis.aA = 1;
  function writeA() { window['bA'] += 1; }
</script>
<script lang="ts">
  globalThis.aB = 1;
  function writeB() { window['bB'] += 1; }
</script>
<button onclick={() => { globalThis.c = 1; }}>a</button>
