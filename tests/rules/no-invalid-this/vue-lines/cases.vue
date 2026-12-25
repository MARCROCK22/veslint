<docs>  </docs>
<script lang="ts">
/** @this Some */
function a() { this; }
/** @this Some */ 
const b = function () { this; };
/** @this Some */  const c = function () { this; };
a; b; c;
export {};
</script>
