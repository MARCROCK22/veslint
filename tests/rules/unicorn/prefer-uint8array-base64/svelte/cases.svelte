<script module lang="ts">
	/* global atob, btoa */
	export const decode = (text: string) => [Buffer.from(text, 'base64'), atob?.(text)];
</script>

<script lang="ts">
	const bytes = new Uint8Array(3);
	const encoded = bytes.toBase64().replaceAll('=', '')
	const text = btoa('a');
</script>

<p title={bytes.toBase64().replaceAll('=', '')}>{btoa(text)} {encoded}</p>
<button onclick={() => Buffer.from(text, 'base64url')}>{decode(text)}</button>
