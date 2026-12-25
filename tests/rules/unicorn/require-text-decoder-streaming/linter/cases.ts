declare const url: string;
{
	async function run() {
		const response = await fetch(url);
		const decoder = new TextDecoder();
		let text = '';
		for await (const chunk of response.body) {
			text += decoder.decode(chunk);
		}
	}
}
{
	async function run() {
		const response = await fetch(url);
		const decoder = new TextDecoder();
		let text = ``;
		for await (const chunk of response.body) {
			text += decoder.decode(chunk);
		}
	}
}
{
	async function run() {
		const response = await fetch(url);
		const decoder = new TextDecoder();
		let text = '';
		for await (const chunk of response.body.values({preventCancel: true})) {
			text += decoder.decode(chunk);
		}
	}
}
{
	async function run() {
		const response = await fetch(url);
		const reader = response.body.getReader();
		const decoder = new TextDecoder();
		let text = '';
		while (true) {
			const {value, done} = await reader.read();
			if (done) break;
			text += decoder.decode(value);
		}
	}
}
