<script module lang="ts">
  let element = document.body;
  let condition = true;
  if (condition) element.classList.add('a'); else element.classList.remove('a');
</script>
<script lang="ts">
  if (element.classList.contains('a')) {
    element.classList.remove('a');
  } else {
    element.classList.add('a');
  }
  element.classList[condition ? 'add' : 'remove']('a');
</script>
<button onclick={() => condition ? element.classList.add('a') : element.classList.remove('a')}>a</button>
<button onclick={() => { if (condition) element.classList.remove('a'); else element.classList.add('a'); }}>a</button>
<button onclick={() => element.classList[condition ? 'add' : 'remove']('a')}>a</button>
{#if condition}
  {@const last = condition ? element.classList.add('a') : element.classList.remove('a')}
  {last} {element.classList[condition ? 'add' : 'remove']('a')}
{/if}
