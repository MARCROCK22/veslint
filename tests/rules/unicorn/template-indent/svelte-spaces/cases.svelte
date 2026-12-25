<script lang="ts">
	declare function dedent(strings: TemplateStringsArray): string;
</script>

<div>
  <p>
    {dedent`
a
b
    `}
  </p>
</div>
<style>
  p {
    color: red;
  }
</style>
