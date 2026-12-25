<script module lang="ts">
  const items = [{ a: 1, b: 2 }];
  const some = items.some(item => item.a) || items.some(item => item.b);
</script>

<script lang="ts">
  const every = items.every(ñ => ñ.a) && items.every(ñ => ñ.b === '😀'.length);
  const kept = items.every(item => item.a) || items.every(item => item.b);
</script>

<p title={items.some(item => item.a) || items.some(item => item.b)}>ñ {items.some(item => item.a) || items.some(item => item.b)}</p>
<button onclick={() => { if (items.every(item => item.a) && items.every(item => item.b)) items.pop(); }}>😀</button>
{#if items.some(item => item.a) || items.some(item => item.b)}<i>{items.some(item => item.a) || items.some(item => item.b)}</i>{/if}
{#each items.some(item => item.a) || items.some(item => item.b) ? items : [] as item}{item.a}{/each}
{#if items}{@const inner = items.some(item => item.a) || items.some(item => item.b)}{inner}{/if}
