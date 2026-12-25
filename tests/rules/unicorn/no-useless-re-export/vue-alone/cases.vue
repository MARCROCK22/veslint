<script lang="ts">
import './b';
import type { X } from './c';
export { first } from './a';
import type { Y } from './c';
export type { Z } from './c';
export * from './a';
</script>
