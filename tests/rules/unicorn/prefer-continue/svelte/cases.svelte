<script module lang="ts">
  const items = [1, 2];
  for (const item of items) {
    if (item > 1) {
      console.log(item);
      console.log('ñ😀');
    }
  }
</script>

<script lang="ts">
  const list = [1, 2, 3];
  function run() {
    for (const item of list) {
      if (item) {
        const value = item;
        console.log(value);
      }
    }
  }
  while (list.length) {
    if (list.pop()) {
      run();
      run();
    } // comment
  }
</script>

<button onclick={() => { for (const item of list) { if (item < 2) { run(); console.log(item); } } }}>ñ😀</button>
