<docs>  </docs>
<script lang="ts">
/// <reference types="foo" />
/// <reference path="./missing.ts" /> /// <reference lib="es5" />
import foo from 'foo';
foo;
/// <reference types="foo" />
export {};
</script>
