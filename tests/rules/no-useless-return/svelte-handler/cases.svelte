<script lang="ts">
  let a = $state(1);
</script>

<button onclick={() => { if (a) { return; } a++; }}>{a}</button>
<button onclick={() => { a++; return; }}>{a}</button>
<button onclick={function () { if (a) { return; } }}>{a}</button>
{#each [a] as item}
  <button onclick={() => { a = item; return; }}>{item}</button>
{/each}
