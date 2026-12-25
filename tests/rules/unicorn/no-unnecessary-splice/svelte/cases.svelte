<script module lang="ts">
  const values = [1, 2, 3];
  values.splice(0, 0);
  values.splice(0);
</script>

<script lang="ts">
  const names = ['é', '😀'];
  names.splice(1, 0);
  names.splice(0, 1);
  if (names) {
    names.splice(0, 0);
  }
  names.splice(names.length, 0, 'ñ');
</script>

<p title={names.splice(0, 1)}>ñ {names.splice(0, 1)}</p>
<button onclick={() => { values.splice(0, 0); values.splice(0); }}>😀</button>
{#if names.splice(0, 1)}<i>{names.splice(0, 1)}</i>{/if}
{names.splice(0)}
