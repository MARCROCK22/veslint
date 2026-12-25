<script lang="ts">
  const list = [1];
  const confirm = String;
  confirm('x');
  alert('x');
  let count = $state(0);
</script>
<button onclick={() => alert('x')}>{confirm('x')}{window.alert(count)}</button>
{prompt('x')}
{#each list as alert}{alert('x')}{window.alert('x')}{/each}
{#each list as window (window)}{window.alert('x')}{alert('x')}{/each}
{#if alert('x')}{@const prompt = String}{prompt('x')}{/if}
{#snippet row(alert: any)}{alert('x')}{confirm('x')}{globalThis.confirm('x')}{/snippet}
{@render row(prompt('x'))}
