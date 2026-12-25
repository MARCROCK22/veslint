<script module lang="ts">
  function size() { return 'ñ'; }
  String(size()); String(size());
</script>

<script lang="ts">
  const count = () => 1;
  const total = Number(count()) + Number(count());
  const shown = () => 1;
  const first = String(shown());
</script>

<p title={String(shown())}>😀 {String(shown())} {total} {first}</p>
{#each [1] as item}{@const inner = () => item}{String(inner())}{String(inner())}{/each}
