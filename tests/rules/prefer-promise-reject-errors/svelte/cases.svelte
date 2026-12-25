<script module lang="ts">
  export const outer = () => Promise.reject(1);
</script>
<script lang="ts">
  let value = $state(1);
  $effect(() => { new Promise((resolve, reject) => { resolve(value); reject('a'); }); });
</script>
{#await Promise.reject('b')}<p>c</p>{:then result}{result}{:catch error}{error}{/await}
{#await new Promise((resolve, reject) => { reject(); }) then result}{result}{/await}
<button onclick={() => Promise.reject()} onfocus={() => new Promise((_, no) => no(undefined))}>{value}</button>
{#snippet row(Promise: any)}{Promise.reject(1)}{/snippet}
