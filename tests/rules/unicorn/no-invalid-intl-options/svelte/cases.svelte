<script module lang="ts">
	const locale = 'en';
	export const price = new Intl.NumberFormat(locale, {styel: 'percent'});
</script>

<script lang="ts">
	const names = new Intl.DisplayNames('en', {style: 'long'} as any);
	const total = (12.5).toLocaleString('en', {maximumFractionDigits: 1, minimumFractionDigits: 2});
</script>

<p>{new Intl.NumberFormat('en', {styel: 'percent'}).format(12)}</p>
<p title={new Date().toLocaleDateString('en', {timeStyle: 'short'})}>{names} {total}</p>
