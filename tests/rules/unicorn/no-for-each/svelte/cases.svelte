<script module lang="ts">
  declare const known: number[];
  declare function use(value: number): void;
  known?.forEach(item => {
    use(item);
  });
</script>
<script lang="ts">
  known?.forEach(item => {
    use(item);
  });
  function run() {
    known?.forEach(item => {
      use(item);
    });
  }
</script>
<button onclick={() => { known?.forEach(item => { use(item); }); }}>a</button>
<button onclick={run}>b</button>
{#if known.length > 0}
  {known.forEach(item => use(item))}
{/if}
