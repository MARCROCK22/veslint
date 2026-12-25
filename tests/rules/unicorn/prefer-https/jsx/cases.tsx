declare namespace JSX { interface IntrinsicElements { a: any; svg: any } type Element = unknown }
declare const port: string;
export const first = <a href="http://a.com:80" title='http://a.com:80'>http://a.com:80 "http://a.com:80" {port}</a>;
export const second = <a>http://a.com:80{port}</a>;
export const third = <svg xmlns="http://a.com" xmlns:a='http://a.com' data-xmlns="http://a.com">'http://a.com:80'</svg>;
export const fourth = <a>&quot;http://a.com:80&quot;@</a>;
