<script module lang="ts">
  export const inModule = 'no' + 'x';
</script>
<script lang="ts">
  const name = 'no';
  const sum = name + 'no';
</script>
<p title={'no'} data-a="no {'no'}">{'no'}{name + 'no'}no</p>
{#if name + 'no' === `no ${sum} no`}
  <button onclick={() => name + 'no'} title={`no`} class:on={'no'}>{`no ${name + 'no'}`}</button>
{/if}
{#each ['no', 'no'] as item (item + 'no')}{item}{/each}
