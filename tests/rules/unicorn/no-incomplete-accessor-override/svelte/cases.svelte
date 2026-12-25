<script module lang="ts">
  class BothA { get value() { return 1; } set value(value) {} }
  class GetterA extends BothA { get value() { return 2; } }
</script>
<script lang="ts">
  class BothB { get value() { return 1; } set value(value) {} }
  class GetterB extends BothB { get value() { return 2; } }
</script>
<button onclick={() => { class Inner extends BothB { set value(value: number) {} } }}>a</button>
