<script module lang="ts">
  export const known = new Date().getTime();
</script>

<script lang="ts">
  let { types }: { types: Record<string, typeof Date> } = $props();
  const time = new Date().getTime();
  const made = $derived(new types['ñ 😀']());
</script>

<p title={new Date().toString()}>{time}{made}{new types['a']().getTime()}</p>
{#if new types.a()}<button onclick={() => new (types.a ?? Date)()}>a</button>{@const later = new Date().getDate()}{later}{/if}
