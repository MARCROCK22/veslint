<script module lang="ts">
  export let shared: string | undefined;
  if (!shared) shared = 'ñ';
</script>
<script lang="ts">
  let value = $state<string | undefined>('');
  let box: { x: { y?: string } } = { x: {} };
  if (!value) {
    value = '😀';
  }
  if (!box.x.y) box.x.y = 'b';
</script>
<button onclick={() => { if (!value) value = 'a'; }}>{value}</button>
<button onclick={() => { if (!box.x.y) { box.x.y = 'a' } }}>a</button>
