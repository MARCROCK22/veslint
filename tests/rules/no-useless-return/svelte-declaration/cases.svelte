<script lang="ts">
  let a = $state(1);
  if (a) {
    return;
  }
</script>

{#if a}
  {let b = a}
  <p>{b}</p>
{/if}
