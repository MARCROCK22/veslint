<script setup lang="ts">
/** Shared value. */ type Box<Type> = { value: Type };
type Local = number;
function read() { return {} as Box<Local>; }
</script>
<script lang="ts">
let late;
if (Math.random()) { late = 1; run(late); }
</script>
