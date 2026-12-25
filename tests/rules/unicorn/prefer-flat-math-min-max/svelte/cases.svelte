<script module lang="ts">
  let a = 1, b = 2, c = 3;
  const smallest = Math.min(a, Math.min(b, c));
</script>

<script lang="ts">
  const biggest = Math.max('é😀'.length, Math.max(b, (c, a)));
  function read() {
    return typeof Math.max(a, Math.max(b /* ñ */, c));
  }
</script>

<p title={Math.min(a, Math.min(b, c))}>ñ {Math.min(a, Math.min(b, c))}</p>
<button onclick={() => { a = Math.max(a, Math.max(b, c)); }}>😀</button>
{#if Math.min(a, Math.min(b, c))}<i>{Math.min(a, Math.min(b, c))}</i>{/if}
{#each [Math.min(a, Math.min(b, c))] as item}{item}{/each}
{#if a}{@const inner = Math.min(a, Math.min(b, c))}{inner}{/if}
