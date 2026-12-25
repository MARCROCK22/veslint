<script module lang="ts">
  export function valid(input: string): boolean {
    try {
      new URL(input);
      return true;
    } catch {
      return false;
    }
  }
</script>

<script lang="ts">
  let isValid = $state(false);
  let { input }: { input: string } = $props();
  try {
    new URL(input);
    isValid = true;
  } catch {
    isValid = false;
  }
</script>

<button onclick={() => { try { new URL(input); isValid = true; } catch { isValid = false; } }}>{isValid}</button>
