<script lang="ts">
  import { start } from '../app'
  import { missing } from '../app' // The last statement has no semicolon.
</script>

<button onclick={() => start(missing)}>{missing}</button>
