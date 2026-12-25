<docs>  </docs>
<script lang="ts">
// a line that is longer than any of the ones after it, so that a column of theirs is in this line too, whatever it is
export class SomeError extends Error {
  constructor(message: string) {
    super(message);     this.message = message;
    this.name = 'Some';
  }
}
export class Foo extends Error {
  constructor() {
    super();
  } }
export {};
</script>
