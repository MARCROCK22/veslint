<script module lang="ts">
  let outer;
  export let value = 1;
</script>
<script lang="ts">
  export let prop;
  export let withDefault: number = 1;
  let state = $state();
  let inner;
  $: doubled = withDefault * 2;
</script>
<button onclick={() => { let local; let other = 1; }}>{inner}{state}{outer}{prop}{doubled}</button>
{#each [1] as item}{@const twice = item * 2}<p>{twice}</p>{/each}
