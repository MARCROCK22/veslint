<script module lang="ts">
  const shared = [1, 2];
  export const inModule = shared.toReversed().find(value => value > 1);
</script>

<script lang="ts">
  const { items }: { items: number[] } = $props();
  const found = items.toReversed().indexOf(1);
</script>

<p title={String(shared.toReversed().find(value => value > 1))}>ñ 😀 {found}{items.toReversed().reduce((sum, value) => sum + value)}</p>
{#if items.toReversed().find(value => value > 1)}<i></i>{/if}
