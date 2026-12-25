<script lang="ts">
export { first, first2 } from './a';
export { second } from './a';
import './b';
export * from './a';
export { far } from './a';
export { a as a, a as b, default } from './a';
export type { Type } from './a';
</script>
