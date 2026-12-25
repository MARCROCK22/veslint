<script module lang="ts">
  declare function join(...values: unknown[]): number;
  const values = [1, 2, 3];
  const total = values.reduce((sum, value) => join(sum, value), 0);
  function inside() {
    const values = [1, 2, 3];
    const nested = values.reduce((sum, value) => join(sum, value));
    return nested;
  }
</script>

<script lang="ts">
  const list = [1, 2, 3];
  const product = list.reduce((ñ, é) => join('😀', ñ, é), 1);
  if (product) {
    const inner = list.reduce((sum, value) => join(sum, value), 0);
    join(inner);
  }

  const sum = list.reduce((sum, value) => sum + value, 0);
</script>

<p title={list.reduce((sum, value) => join(sum, value), 0)}>ñ {list.reduce((sum, value) => join(sum, value), 0)}</p>
<button onclick={() => { const a = list.reduce((sum, value) => join(sum, value), 0); join(a); }}>😀</button>
{#if list.reduce((sum, value) => join(sum, value), 0)}<i>{list.reduce((sum, value) => join(sum, value), 0)}</i>{/if}
{#if list}{@const inner = list.reduce((sum, value) => join(sum, value), 0)}{inner}{/if}
