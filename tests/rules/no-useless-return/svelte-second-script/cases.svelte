<script module lang="ts">
  export const a: number = 1;
  if (a) {
    return;
  }
</script>

<p>{a}</p>

<script lang="ts">
  let b = $state(1);
  if (b) {
    return;
  }
</script>
