<docs>  </docs>
<script lang="ts">
class A {
  private a = 1;   private b: number = 2; private static c = 3;
  constructor(private d: string,     private e = 2) {}
}
new A('a');
export {};
</script>
