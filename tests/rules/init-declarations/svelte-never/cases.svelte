<script lang="ts">
  let { prop }: { prop: number } = $props();
  let state = $state(1);
  let inner;
</script>
<button onclick={() => { let local; let other = 1; }}>{inner}{state}{prop}</button>
{#each [1] as item}{@const twice = item * 2}<p>{twice}</p>{/each}
