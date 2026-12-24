<script lang="ts">
  function last() {}
  function first() {}
  function uses() { first(); last(); }
  function unused() {}
</script>

<p>{uses()}</p>
