<script module lang="ts">
	export const decode = (text: string) => Buffer.from(text, 'hex');
</script>

<script lang="ts">
	const bytes = new Uint8Array(3);
	const encoded = [...bytes].map(byte => byte.toString(16).padStart(2, '0')).join('')
</script>

<p title={[...bytes].map(byte => byte.toString(16).padStart(2, '0')).join('')}>{encoded}</p>
<button onclick={() => Buffer.from(encoded, 'hex')}>{decode(encoded)}</button>
