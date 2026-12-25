<button
  onclick={() => {
    let first = 1;
    let second = 2;
    second = 3;
    console.log(first, second);
  }}>a</button>
{#each [1] as item}
  <button onclick={() => { let inner = item; console.log(inner); }}>b</button>
{/each}
<script lang="ts">
  let after = 1;
  function use() {
    let own = after;
    return own;
  }
  use();
</script>
