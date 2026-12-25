<docs>  </docs>
<script lang="ts">
declare function f(a: number): void;
declare function f(a: string): void;
declare function f(a: boolean): void; declare function f(a: Date): void;
interface A { g(): void;
  g(a: number): void; g(a: string, b: number): void; }
export {};
</script>
