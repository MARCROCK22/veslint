<script module lang="ts">
  String.raw`abc`;
  const plain = String.raw`abc`;
</script>
<script lang="ts">
  String.raw`it's`;
  const run = () => {
    String.raw`abc`;
  };
</script>
<button onclick={run}>{plain}{String.raw`abc`}</button>
{#if plain}
  {String.raw`abc`}
{/if}
