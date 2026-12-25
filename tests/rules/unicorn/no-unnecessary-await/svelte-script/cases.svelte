<script lang="ts">
  const value = await 1;
  if (value) {
    await 2;
  }
  await value;
  await 3;
</script>
