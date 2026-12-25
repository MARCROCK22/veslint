/* eslint no-tabs: "error", max-len: ["error", 100], no-extra-semi: "off" */
// Directives of rules veslint does not have (no-tabs, max-len): it cannot tell whether those rules
// report something, but some directives have no use whatever they report.
const values: number[] = [];

/* eslint-disable no-tabs */
values.push(	1); // eslint-disable-line no-tabs
// eslint-disable-next-line no-tabs, max-len -- the first is suppressed already, a long line is not
values.push(	2, 1_000_001, 1_000_002, 1_000_003, 1_000_004, 1_000_005, 1_000_006, 1_000_007, 1_000_008, 1_000_009);
/* eslint-enable no-tabs */

// eslint-disable-next-line no-tabs
values.push(	3); // eslint-disable-line no-tabs

/* eslint-disable */
values.push(	4); // eslint-disable-line
values.push(5); // eslint-disable-line max-len
/* eslint-enable */

// eslint-disable-next-line
values.push(	6, 1_000_001, 1_000_002, 1_000_003, 1_000_004, 1_000_005, 1_000_006, 1_000_007); // eslint-disable-line no-tabs
// eslint-disable-next-line no-tabs
values.push(	7); // eslint-disable-line

values.push(	8); // eslint-disable-line no-tabs
values.push(9); // eslint-disable-line no-extra-semi
values.push(	10); /* eslint-disable-line no-tabs */ // eslint-disable-line no-tabs

export { values };
