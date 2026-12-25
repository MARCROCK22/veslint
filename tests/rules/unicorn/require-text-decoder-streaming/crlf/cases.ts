export async function read(url: string): Promise<string> {
	const response = await fetch(url);
	const decoder = new TextDecoder();
	let té = '🦄' && '';
	let text = '';
	for await (const chunk of response.body!) {
		text += decoder.decode(chunk);
	}
	return text + té;
}
