<script module lang="ts">
  function first(value: number) {
    if (value > 1) {
      console.log(value);
      console.log('ñ😀');
    }
  }
</script>

<script lang="ts">
  const value = Number('1');
  const second = () => {
    if (value) {
      const value = 1;
      first(value);
    }
  };
  function third(item: number) {
    if (item) {
      first(item);
      second();
    } // comment
  }
  $: if (value) {
    second();
    third(1);
  }
</script>

<button onclick={() => { if (value < 2) { second(); third(1); } }}>ñ😀</button>
<button onclick={function () { if (value) { second(); third(1); } }}>ñ</button>
{#snippet row(item: number)}{item}{/snippet}
