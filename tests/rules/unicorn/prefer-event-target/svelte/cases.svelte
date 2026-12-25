<script module lang="ts">
  export class A extends EventEmitter {}
</script>
<script lang="ts">
  const emitter = new EventEmitter();
  class B extends EventEmitter {}
</script>
<button onclick={() => new EventEmitter()}>{new EventEmitter()}</button>
{#if emitter}
  {@const { EventEmitter } = require('eventemitter3')}
  {@const Other = class extends EventEmitter {}}
  {new EventEmitter()}
{/if}
