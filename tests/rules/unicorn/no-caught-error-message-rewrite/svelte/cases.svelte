<script module lang="ts">
  try { JSON.parse(''); } catch (error: any) { error.message = 'a'; throw error; }
  function parseA() {
    try { JSON.parse(''); } catch (error: any) {
      error.message += 'é';
      throw error;
    }
  }
</script>
<script lang="ts">
  try { JSON.parse(''); } catch (error: any) { error.message = 'a'; throw error; }
  function parseB() {
    try { JSON.parse(''); } catch (error: any) {
      error.message += 'é';
      throw error;
    }
  }
</script>
<button onclick={() => { try { JSON.parse(''); } catch (error) { error.message = 'c'; throw error; } }}>a</button>
