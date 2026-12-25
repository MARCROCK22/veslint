<script module lang="ts">
  declare const a: boolean, b: boolean;
  function first() {
    if (a) return 'ñ😀';
    if (b) return 'ñ😀';
  }
  if (a) throw new Error('a');
</script>

<script lang="ts">
  if (b) throw new Error('a');
  const value = Number('1');
  function second(x: string | number) {
    if (value) return x;
    if (a) return x;
    if (typeof x === 'string') return first();
    if (typeof x === 'number') return first();
    if (typeof x === 'string') return x;
    if (typeof x === 'number') return x;
  }
  if (a) throw new Error('b');
  if (b) throw new Error('b');
</script>

<button onclick={() => { if (value) { return 1; } if (second(1)) { return 1; } }}>ñ😀</button>
<p title={(() => { if (value) return 'ñ'; if (second(1)) return 'ñ'; })()}>a</p>
{#if value}<i>a</i>{/if}
{#if a}<i>a</i>{/if}
