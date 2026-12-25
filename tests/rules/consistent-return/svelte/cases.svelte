<script module lang="ts">
  export function outer(a: string) { if (a) return 1; }
</script>
<script lang="ts">
  let count = 0;
  function inner() { if (count) return 1; return; }
  $: doubled = (() => { if (count) return 1; })();
</script>
<button onclick={() => { if (count) return 1; }}>{inner()}</button>
{#each [1] as item}{(() => { if (item) return 1; return; })()}{/each}
{#snippet row(a: number)}{((x: number) => { if (x) return 1; })(a)}{/snippet}
<p>{outer('')}{doubled}</p>
