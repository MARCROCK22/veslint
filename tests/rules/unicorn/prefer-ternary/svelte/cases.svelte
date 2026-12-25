<script module lang="ts">
  declare const test: boolean;
  function pick(): number {
    if (test) {
      return 1;
    }
    return 2;
  }
  let first: number = 1;
</script>
<script lang="ts">
  if (test) {
    first = 2;
  }
  let second: number = 1;
  if (test) {
    second = 2;
  }
  let third: number;
  if (test) {
    third = 1;
  } else {
    third = 2;
  }
</script>
<button onclick={() => {
  let inner: number = 1;
  if (test) {
    inner = 2;
  }
  return inner;
}}>{first + second + third + pick()}</button>
