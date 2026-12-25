<script module lang="ts">
  export type Known = { a: 'ñ 😀' } | string;
</script>

<script lang="ts">
  let { value }: { value: { a: string } | string } = $props();
  type Local = { a: string } | /* why */ number;
  const local = $derived(value as unknown as Local);
</script>

<p title={(value as { a: string } | string) as string}>{value}{local}</p>
{#snippet row(item: { a: string } | string)}{item}{/snippet}
{@render row('a')}
