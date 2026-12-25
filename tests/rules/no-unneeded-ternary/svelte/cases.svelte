<script lang="ts">
  let { a, b }: { a: any; b: any } = $props();
  const c = a ? true : false;
</script>
<p title={a ? true : false} class="x{a?true:true}" hidden={(a === b) ? false : true}>{c}{a?true:true}{(a || b) ? false : true}{a ? a : b}</p>
{#if a ? false : true}{a ? true : false}{/if}
{#each (a ? true : false) as item}{(a) ? a : (b ?? item)}{/each}
{@html a?true:true}
