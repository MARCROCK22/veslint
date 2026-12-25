<script lang="ts">
  const x = Object.defineProperty({}, 'a', { set(v) {} });
  class Local { static set a(v: number) {} }
</script>
<p title={{ set a(v: number) {} } as any}>{Object.defineProperty(x, 'b', { set(v) {} })}</p>
{#each [{ get b() { return 1; }, set b(v) {}, set c(v) {} }] as { b }}{b}{/each}
