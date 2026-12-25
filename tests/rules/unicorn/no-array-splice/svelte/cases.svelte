<script module lang="ts">
  function remove() {
    let values = [1, 2, 3];
    values.splice(1, 1);
    return values.length;
  }

  let top = [1, 2, 3];
  top.splice(1, 1);
</script>

<script lang="ts">
  let own = [1, 2, 3];
  own.splice(1, 1);
  let ñandú = ['é', '😀'];
  ñandú.splice(1, 1);
  let used = [1, 2, 3];
  used.splice(1, 1);
</script>

<p title={used.length}>ñ {used.length}</p>
<button onclick={() => { let local = ['é']; local.splice(1, 1); top.splice(1, 1); }}>😀</button>
{#if used.length}<i>{used.length}</i>{/if}
{own.splice(1, 1)}
