<script module lang="ts">
  document.addEventListener('keydown', event => {
    if (event.keyCode === 13) document.body.remove();
  });
</script>
<script lang="ts">
  function handle(event: KeyboardEvent) {
    if (event.keyCode === 65) document.body.remove();
    const { which } = event;
    return which;
  }
  document.addEventListener('keyup', ({ charCode }) => { handle(charCode as never); });
</script>
<button onclick={() => { document.addEventListener('keydown', event => { if (event.which === 27) document.body.remove(); }); }}>a</button>
<button onclick={() => (event: KeyboardEvent) => event.keyCode}>a</button>
<input onkeydown={event => event.keyCode} />
<input onkeydown={(event: KeyboardEvent) => { if (event.keyCode === 13) handle(event); }} />
<input onkeydown={({ which }: KeyboardEvent) => which} />
