<script lang="ts">
  let { a, b }: { a: boolean; b: boolean } = $props();
  const text = a ? 1 : b ? 2 : 3;
</script>
<p title={a ? 'x' : b ? 'y' : 'z'} class="c {a ? 'x' : (b ? 'y' : 'z')}">{text}{a ? 1 : b ? 2 : 3}</p>
{#if a ? b : b ? a : b}{a ? 1 : 2}{/if}
