<script lang="ts">
  function nothing(): void {}
  async function later(): Promise<void> {}
  let shown = $state(true);
  nothing();
  const inner = () => nothing();
</script>

{nothing()}
{shown && nothing()}
{shown ? nothing() : 'x'}
{@html nothing()}
<p title={nothing()} class="a {nothing()}">{(nothing())}</p>
<button onclick={() => nothing()}>a</button>
<button onclick={() => { nothing(); inner(); }}>b</button>
{#if nothing()}a{:else if nothing()}b{/if}
{#each [nothing()] as item (nothing())}{item}{/each}
{#key nothing()}c{/key}
{#await later() then value}{value}{later()}{:catch error}{error}{/await}
{#snippet row(value: number)}{nothing()}{value}{/snippet}
{@render row(nothing())}
{#if shown}{@const constant = nothing()}{constant}{/if}
