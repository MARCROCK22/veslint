<script lang="ts">
  function f() {
    ;'not a directive';
    return 1;
  };
  'not a directive either'
  if (f()) {
    f();
  };
  'the string of an expression' + f();
</script>
<p>{f()}</p>
