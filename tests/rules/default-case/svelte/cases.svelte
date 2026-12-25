<script lang="ts">
  let a = $state(1);
  function run() {
    switch (a) {
      case 1: // no default
    }
    switch (a) { case 1: a = 2; }
  }
</script>
<button onclick={() => { switch (a) { case 1: run(); /* no default */ } }}>x</button>
<button onclick={() => { switch (a) { case 1: run(); } }}>{a}</button>
