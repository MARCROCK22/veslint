<script lang="ts">
  export let a = undefined;
  let b: string | undefined;
  $: b = undefined;
</script>
<p title={undefined} on:click={() => undefined}>{a}{b}{undefined}{a === undefined ? 1 : 2}</p>
{#each undefined as item (undefined)}{item}{/each}
{#if undefined}{@const c = undefined}{c}{/if}
