<script module lang="ts">
  declare const s: string;
  if (s === 'a') {
    s;
  }
  if (s === 'ñ😀') {
    s;
  }
</script>

<script lang="ts">
  if (s === 'c') {
    console.log(s);
  }
  if (s === 'd') {
    console.log(s);
  }
  const flag = s === 'a';
  function run() {
    if (flag) {
      s;
    }
    if (!flag) {
      s;
    }
  }
</script>

<button onclick={() => { if (s === 'a') { run(); } if (s === 'b') { run(); } }}>ñ😀</button>
{#if s === 'a'}a{/if}
{#if s === 'b'}b{/if}
