// Only the nodes of the selectors, each one once.
declare function log(...values: string[]): void;
declare function t(value: string): string;
log('no', `no`, t('no'));
export const a1 = 'no';
export const a2 = { no: 'no', key: ['no'] };
export const a3 = `no ${'no'}`;
t('no');
