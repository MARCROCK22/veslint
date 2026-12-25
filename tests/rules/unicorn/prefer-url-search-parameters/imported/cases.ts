import { URLSearchParams } from 'node:url';

declare const query: string;
export const pairs = query.split('&').map(pair => pair.split('='));
export const params = new URLSearchParams(query.split('&').map(pair => pair.split('=')));
