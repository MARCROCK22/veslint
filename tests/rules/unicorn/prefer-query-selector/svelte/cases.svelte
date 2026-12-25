<script module lang="ts">
  const early = document.getElementById('a');
</script>
<script lang="ts">
  let element = document.body;
  const items = element.getElementsByClassName('a b');
  const item = document.getElementsByTagName('li')[0];
</script>
<button onclick={() => document.getElementById('a')}>a</button>
<button onclick={() => { element.getElementsByTagName('li').item(0); }}>a</button>
{#if document.getElementById('a')}
  {@const found = element.getElementsByClassName('a')[0]}
  {found} {document.getElementsByName('a')}
{/if}
{#each element.getElementsByClassName('a') as one}{one}{/each}
