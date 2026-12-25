// unicorn/escape-case (81.0.2): the value of a JSX attribute has no escapes, a string in braces has them.
declare function Icon(properties: { title: string; children?: unknown }): any;
export const plain = <Icon title="\xa9\ud834\u{1d306}" />;
export const braces = <Icon title={'\xa9'} />;
export const nested = <Icon title="a">{`\u{1d306}`}\xa9</Icon>;
