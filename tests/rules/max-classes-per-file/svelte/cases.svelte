<p>{first.name}</p>
<script module lang="ts">
  export class First {}
</script>
<script lang="ts">
  class Second {}
  const first = new Second() as unknown as { name: string };
</script>
<p title={class {}.name}>x</p>
<style>p { color: red }</style>
