<button
  onclick={() => {
    if (Math.random() > 0.5) {
      function inner() {}
      var variable = 1;
      inner();
      console.log(variable);
    }
  }}>a</button>
<script lang="ts">
  if (Math.random() > 0.5) {
    function other() {}
    other();
  }
</script>
