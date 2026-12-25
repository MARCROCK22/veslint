<script module lang="ts">
  document.body.classList.add('a b');
</script>
<script lang="ts">
  let element = document.body;
  const spaced = 'a b';
  const list = element.classList;
  element.classList.toggle('');
  list.add(spaced);
  new Set<string>().add('');
</script>
<button onclick={() => element.classList.add('a b', '')}>a</button>
<button onclick={() => { list.remove(' '); }}>a</button>
{#if element.classList.replace('a b', '')}
  {@const empty = ''}
  {element.classList.add(empty)} {list.toggle('a b')}
{/if}
