<script module lang="ts">
  class OrderA {
    method() {}

    field = 1;

    // The constructor.
    constructor() {}
  }
</script>
<script lang="ts">
  class OrderB {
    method() {}

    field = 1;

    // The constructor.
    constructor() {}
  }
</script>
<button onclick={() => { class Inner { method() {} field = 1; } }}>a</button>
