import escape from 'escape-string-regexp';
declare const text: string;
export const a = [text
	.trim()
	.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), escape(
	text,
)];
