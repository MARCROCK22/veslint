<script lang="ts">
export default {};

declare module 'a' {
  const a: number;
  export default a;
}
declare module 'b' {
  export default function named(): void;
}
declare module 'c' {
  export default class Named {}
}
</script>
