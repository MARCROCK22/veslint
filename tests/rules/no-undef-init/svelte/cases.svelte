<script lang="ts">
  export let a = undefined;
  export let b: string | undefined = undefined;
  let c = undefined
</script>
<button on:click={() => { let d = undefined; var e = undefined; const f = undefined; }}>{a}{b}{c}</button>
{#each [1] as item}
  {@const g = undefined}
  {@const h = item}
  {g}{h}
{/each}
