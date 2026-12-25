<script module lang="ts">
  let total = 'a';
  total = `${total}b`;
</script>
<script lang="ts">
  let text = $state('ñ');
  let count = $state(0);
  text = `${text}😀`;
</script>
<button onclick={() => (text = `${text}b`)}>{text}{total}</button>
<button onclick={() => { count = count + 1; }}>{count}</button>
