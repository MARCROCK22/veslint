<script lang="ts">
  const a = /(a)/;
  const b = new RegExp('(a)');
</script>
<p title={'x'.replace(/(a)/, '')} class="{/(a)(b)/.source}">{a}{b}{new RegExp('(a)')}{RegExp(`(a)`)}</p>
