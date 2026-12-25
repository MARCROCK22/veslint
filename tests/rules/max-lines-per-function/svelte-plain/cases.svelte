<script lang="ts">
  const list = [1];
</script>
{#each list as item}
  <button onclick={() => {

    // c
    item;
  }}>{item}</button>
{/each}
