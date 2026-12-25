<script lang="ts">
import { ref } from 'vue'
const count = ref(0)
let changed = ref(1)
declare const other: boolean
if (other && count) {}
if (other || (other && count)) {}
while (other && count) {}
if (other && changed) {}
!(other || count)
const a = other && count
const b = (other && count) ? 1 : 2
const c = other ? other && count : 3
const d = `${other && count}`
const e = tag`${other && count}`
const f = (other ?? count) + 1
switch (other || count) { default: }
const g = [other && count]
const h = count && other
fn(other && count)
typeof (other || count)
declare function fn(x: unknown): void
declare function tag(...x: unknown[]): string
</script>
