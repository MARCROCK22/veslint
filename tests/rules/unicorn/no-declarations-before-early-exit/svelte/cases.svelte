<script module lang="ts">
  declare const a: boolean;
  const first = 'ñ😀';
  if (a) throw new Error('a');
  console.log(first);
</script>

<script lang="ts">
  const second = 1;
  if (a) throw new Error('b');
  console.log(second);
  function run() {
    const value = 1;
    if (second) {
      return;
    }
    console.log(value);
  }
</script>

<button onclick={() => { const value = 1; if (second) { return; } run(); console.log(value); }}>ñ😀</button>
{#if a}{@const value = 1}{value}{/if}
