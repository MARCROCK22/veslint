<script module lang="ts">
  async function early(event: Event) { await Promise.resolve(); event.preventDefault(); }
  document.addEventListener('click', early);
</script>
<script lang="ts">
  async function handler(event: MouseEvent) {
    event.preventDefault();
    await Promise.resolve();
    event.stopPropagation();
    setTimeout(() => event.preventDefault());
  }
  function* generated(event: Event) { event.preventDefault(); }
</script>
<button onclick={handler}>a</button>
<button onclick={async event => { await Promise.resolve(); event.preventDefault(); }}>a</button>
<button onclick={event => { setTimeout(() => event.preventDefault()); }}>a</button>
{#each [new Event('a')] as event}{event.preventDefault()}{/each}
{#snippet part(event: Event)}{event.preventDefault()}{/snippet}
{[...generated(new Event('a'))].length}
