<script module lang="ts">
  const names: Record<string, string> = { é: '😀' };
  for (const ñ of Object.keys(names)) console.log('é😀', names[ñ]);
  export const keys = Object.entries(names).map(([key, value]) => key);
</script>

<script lang="ts">
  const { object }: { object: Record<string, number> } = $props();
  const own = $derived(Object.keys(object).map(key => object[key]));
  function print() {
    for (const key of Object.keys(object)) { console.log(key, object[key]); }
  }
</script>

<p title={Object.keys(object).map(key => object[key]).join()}>ñ {Object.entries(object).map(([key, value]) => value)}</p>
{#each Object.entries(object).flatMap(([key, value]) => key) as x}{x}{print()}{/each}
{#each Object.keys(object) as key}{object[key]}{/each}
