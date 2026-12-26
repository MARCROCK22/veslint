<docs>  </docs>
<script lang="ts">
// a line that is longer than any of the ones after it, so that a column of theirs is in this line too, whatever it is
class A {
  constructor() {
    this.a = 1;     this.b = 2;
  }
}
class B { b?: number;
  constructor() { this.b = 1; } }
new A(); new B();
export {};
</script>
