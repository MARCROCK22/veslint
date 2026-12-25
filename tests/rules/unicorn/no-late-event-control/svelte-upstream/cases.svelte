<script lang="ts">
  // The cases of the rule's tests for Svelte.
  const events = [new Event('a')];
  const promise = Promise.resolve(new Event('a'));
  const ready = () => Promise.resolve();
</script>
{#each events as event}{event.preventDefault()}{/each}
{#each events as event}<button onclick={() => event.preventDefault()}>Click</button>{/each}
{#await promise then event}{event.preventDefault()}{/await}
{#snippet label(event)}{event.preventDefault()}{/snippet}
<button onclick={async event => { await ready(); event.preventDefault(); }}>Click</button>
{#each events as event}<button onclick={event => setTimeout(() => event.preventDefault())}>Click</button>{/each}
