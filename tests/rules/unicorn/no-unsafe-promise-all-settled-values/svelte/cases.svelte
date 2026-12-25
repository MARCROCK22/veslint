<script module lang="ts">
  export async function load() {
    const first = await Promise.allSettled([Promise.resolve(1)]);
    return first.map((result: any) => result.value);
  }
</script>

<script lang="ts">
  let { results }: { results: PromiseSettledResult<string>[] } = $props();
  function run() {
    results.map((result: any) => result.value);
    results.map(result => result.status === 'fulfilled' ? result.value : 'ñ😀');
    Promise.allSettled([1]).then(results => results.map((result: any) => result.value));
  }
</script>

<p title={results.map((result: any) => result.value).join()}>{results.map(({ value }: any) => value)}</p>
<button onclick={() => { run(); results.map((result: any) => result.value); }}>ñ</button>
{#each results.map((result: any) => result.value) as value}{value}{/each}
