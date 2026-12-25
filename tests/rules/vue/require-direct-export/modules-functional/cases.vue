<script lang="ts">
export default function component() {
  function inner() {
    return 1;
  }
  inner();
}

declare module 'a' {
  const a: number;
  export default a;
}
declare module 'b' {
  export default function named(): void;
}
</script>
