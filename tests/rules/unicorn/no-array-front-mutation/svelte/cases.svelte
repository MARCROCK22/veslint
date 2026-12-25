<script module lang="ts">
  const queue = [1, 2, 3];
  queue.shift();
  const set = new Set<number>() as Set<number> & {shift(): void};
  set.shift();
</script>

<script lang="ts">
  const names: string[] = ['é'];
  names.unshift('😀');
</script>

<p title={queue.shift()}>ñ {queue.shift()}</p>
<button onclick={() => { names.unshift('a'); names.push('b'); }}>😀</button>
{#if queue.shift()}<i>{queue.shift()}</i>{/if}
{#each names as item}{item}{names.unshift(item)}{/each}
