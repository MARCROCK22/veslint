<script setup lang="ts">
import type { typed } from './a'
import { type inline, value } from './b'
interface iface {}
declare global {}
defineProps<{ typed: string, inline: string, value: string, iface: string, undef: string, both: string }>()
type both = string
const both = 1
undef
</script>
