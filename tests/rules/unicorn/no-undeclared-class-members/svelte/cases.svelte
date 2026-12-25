<script module lang="ts">
  class MembersA {
    declared = 1;
    method() { return this.declared + this.missing; }
  }
</script>
<script lang="ts">
  class MembersB {
    declared = 1;
    method() { return this.declared + this.missing; }
  }
</script>
<button onclick={() => { class Inner { method() { return this.missing; } } }}>a</button>
