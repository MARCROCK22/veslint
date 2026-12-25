<script lang="ts">
  // The cases of the rule's tests for Svelte.
  const events = [new Event('a')];
  const promise = Promise.resolve(new Event('a'));
  const ready = () => Promise.resolve();
  const log = (value: unknown) => console.log(value);
</script>
{#each events as event}{event.currentTarget}{/each}
{#each events as event}<button onclick={() => log(event.currentTarget)}>Click</button>{/each}
{#await promise then event}{event.currentTarget}{/await}
{#snippet label(event)}{event.currentTarget}{/snippet}
<button onclick={async event => { await ready(); log(event.currentTarget); }}>Click</button>
{#each events as event}<button onclick={event => setTimeout(() => log(event.currentTarget))}>Click</button>{/each}
