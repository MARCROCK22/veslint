export {};
declare const React: any;
declare const dynamic: string;
declare const properties: {content: string};
const header = 'Content-Security-Policy';
const policy = "default-src 'self'; frame-ancestors 'none'";
let variable = 'sandbox';

export const reported = <>
	<meta httpEquiv="Content-Security-Policy" content="frame-ancestors 'none'" />
	<meta http-equiv="content-security-policy" content="sandbox" />
	<meta httpEquiv="CONTENT-SECURITY-POLICY" content="report-uri /a" />
	<meta httpEquiv="Content-Security-Policy" content="default-src 'self'; Frame-Ancestors 'none'; sandbox; report-uri /a; sandbox b" />
	<meta httpEquiv="Content-Security-Policy" content="	sandbox	allow-scripts;;
		FRAME-ANCESTORS" />
	<meta content="sandbox" httpEquiv="Content-Security-Policy" />
	<meta httpEquiv={'Content-Security-Policy'} content={'sandbox'} />
	<meta httpEquiv={header} content={policy} />
	<meta httpEquiv={`Content-Security-Policy`} content={`sandbox; ${'report-uri'}`} />
	<meta httpEquiv="Content-Security-Policy" content={'sand' + 'box'} />
	<meta httpEquiv="Content-Security-Policy" content={dynamic ? 'sandbox' : 'sandbox'} />
	<meta httpEquiv="Content-Security-Policy" content={'sandbox' as string} />
	<meta httpEquiv="Content-Security-Policy" content={/* why */ 'sandbox'} />
	<meta httpEquiv="Content-Security-Policy" content="&#115;andbox; é" id="a">a</meta>
	<meta httpEquiv="Content-Security-Policy" content="img-src a;&#10;sandbox" />
</>;

export const notReported = <>
	<meta httpEquiv="Content-Security-Policy" content="default-src 'self'" />
	<meta httpEquiv="Content-Security-Policy" content="sandboxed; report-to a; x-sandbox" />
	<meta httpEquiv="Content-Security-Policy" content="default-src sandbox" />
	<meta httpEquiv="Content-Security-Policy" content="sandbox" />
	<meta httpEquiv="Content-Security-Policy" content="" />
	<meta httpEquiv="Content-Security-Policy" content />
	<meta httpEquiv="Content-Security-Policy" content={dynamic} />
	<meta httpEquiv="Content-Security-Policy" content={variable} />
	<meta httpEquiv="Content-Security-Policy" content={1} />
	<meta httpEquiv="Content-Security-Policy" content={/* nothing */} />
	<meta httpEquiv="Content-Security-Policy" />
	<meta httpEquiv="Content-Security-Policy-Report-Only" content="sandbox" />
	<meta httpEquiv=" Content-Security-Policy" content="sandbox" />
	<meta httpEquiv content="sandbox" />
	<meta httpEquiv={dynamic} content="sandbox" />
	<meta name="Content-Security-Policy" content="sandbox" />
	<meta httpEquiv="Content-Security-Policy" http-equiv="a" content="sandbox" />
	<meta httpEquiv="Content-Security-Policy" content="sandbox" content="sandbox" />
	<meta {...properties} httpEquiv="Content-Security-Policy" content="sandbox" />
	<meta httpEquiv="Content-Security-Policy" x:content="sandbox" />
	<Meta httpEquiv="Content-Security-Policy" content="sandbox" />
	<META httpEquiv="Content-Security-Policy" content="sandbox" />
	<React.meta httpEquiv="Content-Security-Policy" content="sandbox" />
	<svg:meta httpEquiv="Content-Security-Policy" content="sandbox" />
</>;
variable = 'a';
