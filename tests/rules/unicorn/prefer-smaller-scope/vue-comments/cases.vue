<script setup lang="ts">
/** Shared value. */ type Box<Type> = { value: Type };
type Local = number;
function read() { return {} as Box<Local>; }
</script>
