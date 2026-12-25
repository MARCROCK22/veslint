<script module lang="ts">
  console.log('module');
</script>
<script lang="ts">
  const list = [1];
  console.log('x');
  function run() {
    console.log('x');
    console.warn('x');
  }
  { console.log('x'); }
</script>
<button onclick={() => { console.log('x'); run(); }}>{console.log('x')}</button>
<button onclick={console.log}>x</button>
{#each list as console}{console.log('x')}{/each}
{#if console.log('x')}{@const y = console.log('x')}{y}{/if}
{@html console.log('x')}
