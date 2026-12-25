<script module lang="ts">
  const all: unknown[] = [];
  for (const item of ['ñ', '😀']) all.push(item);
</script>

<script lang="ts">
  for (const item of [1, 2]) { all.push(item); }
  for (const item of [1, 2, 3]) { all.push(item); }
</script>

<p title={(() => { for (const item of [1, 2]) all.push(item); })()}>ñ {(() => { for (const item of [1, 2]) all.push(item); })()}</p>
<button onclick={() => { for (const item of [1, 2]) all.push(item); }}>😀</button>
{#if (() => { for (const item of [1, 2]) all.push(item); })()}<i>{(() => { for (const item of [1, 2]) all.push(item); })()}</i>{/if}
{#each [1, 2] as item}{all.push(item)}{/each}
