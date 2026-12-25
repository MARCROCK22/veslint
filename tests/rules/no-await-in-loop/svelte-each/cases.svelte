<script lang="ts">
  const list = [Promise.resolve(1)];
</script>
{#each list as item}{#await item}wait{:then value}{value}{/await}{/each}
<button onclick={async () => { for (const x of list) { await x; } }}>x</button>
