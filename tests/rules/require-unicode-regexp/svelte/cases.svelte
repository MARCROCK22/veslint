<script lang="ts">
  const a = /a/;
  const b = new RegExp('a');
</script>
<p title={'x'.replace(/a/, '')} class="{/a/g.source}">{a}{b}{new RegExp('a')}{RegExp(`a`, `g`)}{new RegExp('a', )}</p>
