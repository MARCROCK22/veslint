<script module lang="ts">
  async function early(event: Event) { await Promise.resolve(); console.log(event.currentTarget); }
  document.addEventListener('click', early);
</script>
<script lang="ts">
  async function handler(event: MouseEvent) {
    const target = event.currentTarget;
    await Promise.resolve(target);
    console.log(event.currentTarget);
    setTimeout(() => console.log(event.currentTarget));
  }
</script>
<button onclick={handler}>a</button>
<button onclick={async event => { await Promise.resolve(); console.log(event.currentTarget); }}>a</button>
<button onclick={event => { setTimeout(() => console.log(event.currentTarget)); }}>a</button>
{#each [new Event('a')] as event}{event.currentTarget}{/each}
{#snippet part(event: Event)}{event.currentTarget}{/snippet}
