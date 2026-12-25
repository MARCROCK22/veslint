<script module lang="ts">
  export async function outer() { return 1; }
</script>
<script lang="ts">
  let value = $state(1);
  $effect(() => { (async () => { value = 2; })(); });
  const load = async () => { await outer(); };
  class Inner { a = value
    async [0]() { value; } }
  void Inner;
</script>
{#each [1] as item (item)}
  <button onclick={async () => { value = item; }} onfocus={async function () { await load(); }} onblur={async (event) => event}>{item}</button>
{/each}
{#await (async () => value)() then result}{result}{/await}
{#snippet row(a = async () => { value; })}{a}{/snippet}
