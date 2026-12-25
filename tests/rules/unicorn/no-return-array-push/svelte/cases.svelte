<script module lang="ts">
  const values = [1, 2, 3];
  function add() {
    return values.push(1);
  }

  export const router = {push(value: string) {}};
  export const routed = router.push('/');
</script>

<script lang="ts">
  const names = ['é', '😀'];
  const length = names.push('ñ');
  names.push('a');
</script>

<p title={names.push('b')}>ñ {names.push('b')}</p>
<button onclick={() => { const add = () => { return names.push('a'); }; add(); }}>😀</button>
{#if names.push('b')}<i>{names.push('b')}</i>{/if}
<button onclick={() => names.push('c')}>c</button>
<button onclick={() => void names.push('c')}>c</button>
