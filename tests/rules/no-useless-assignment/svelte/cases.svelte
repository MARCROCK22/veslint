<p>{early}</p>
{#each list as item}
  <button onclick={() => { let inner = 1; inner = item; console.log(inner); inner = 2; }}>{item}</button>
  {(count = item)}
{/each}
<script lang="ts">
  const list = [1, 2];
  let early = 1;
  early = 2;
  let count = 0;
  count = 1;
  function used() {
    let value = 1;
    value = 2;
    return value;
  }
  used();
</script>
<p>{count}</p>
