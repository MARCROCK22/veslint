<script lang="ts">
  const object = { a() { return 1; }, b() { return 2; } };
  const mixed = { a() { return 1; }, b() { return this; } };
</script>

<p title={{ a() { return 1; }, b() { return 2; } }.a() + object.a()}>ñ {{ a() { return 1; }, b() { mixed.a(); } }.a()}</p>
