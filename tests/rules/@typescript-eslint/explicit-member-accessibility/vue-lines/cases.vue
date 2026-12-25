<docs>  </docs>
<script lang="ts">
class A {
  constructor(readonly a: number,     readonly b = 2) {}
  method(): void {}
  get value(): number { return 1; }   prop = 1; public other = 2;
}
new A(1);
export {};
</script>
