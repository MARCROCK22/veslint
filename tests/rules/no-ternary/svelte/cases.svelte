<script lang="ts">
  let { a }: { a: boolean } = $props();
  const text = a ? 1 : 2;
</script>
<p title={a ? 'x' : 'y'}>{text}{a ? 1 : 2}</p>
{#each a ? [1] : [2] as item (item ? 1 : 2)}{item}{/each}
{#await a ? text : 1 then value}{value}{/await}
