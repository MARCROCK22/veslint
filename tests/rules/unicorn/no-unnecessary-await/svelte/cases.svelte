<script module lang="ts">
  const load = async () => await 1;
  await 1;
</script>
<script lang="ts">
  const value = await 1;
  async function run() {
    await 'use strict';
  }
  await 'use strict';
</script>
<button onclick={async () => { await load(); await run(); await value; await 2; }}>a</button>
