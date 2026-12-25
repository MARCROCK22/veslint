// http://a.com
// http://a.com/
// http://a.com.
// http://a.com..
// http://a..com
// http://.com
// http://com
// http://com.
// http://a.b.c.d.co
// http://A.COM
// http://a.COM.
// http://a.c0m
// http://a.123
// http://a.0x1
// http://a.0xg
// http://a.1a
// http://1.2.3.4
// http://1.2.3
// http://0x7f.1
// http://1.2.3.4.
// http://1.2.3.4.com
// http://256.256.256.256
// http://a.test
// http://a.TEST
// http://test
// http://a.testing
// http://a.local
// http://a.localhost.
// http://a.onion
// http://a.internal
// http://a.invalid
// http://a.example
// http://a.localdomain
// http://user@a.com
// http://user:pass@a.com
// http://a.com@b.test
// http://a.test@b.com
// http://a.com:80
// http://a.com:080
// http://a.com:8080
// http://a.com:180
// http://a.com:
// http://a.com:99999
// http://a.com:80a
// http://a.com:0
// http://a.com:80:80
// http://a.test:80
// http://a_b.com
// http://a-b.com
// http://-a.com
// http://a%2ecom
// http://a%2Ftest.com
// http://a%20b.com
// http://a%zz.com
// http://a|b.com
// http://a^b.com
// http://a*b.com
// http://a$b.com
// http://a&b=c.com
// http://a~b.com
// http://a+b.com
// http://[a.com
// http://[::1
// http://a.com[
// http://münchen.de
// http://MÜNCHEN.DE
// http://例え.テスト
// http://例え。com
// http://ｅｘａｍｐｌｅ．ｃｏｍ
// http://a.ｌｏｃａｌ
// http://a.𝒸ℴ𝓂
// http://１.２.３.４
// http://xn--mnchen-3ya.de
// http://a.xn--p1ai
// http://m%C3%BCnchen.de
// http://m%FFnchen.de
// http://münchen.de:80
// http://münchen.de:99999
// http://ü@a.test
// http://a.­com
// http://ß.de
// http://​com
// http://é
// http://a.com?q
// http://a.com#h
// http://a.com?q=http://b.com
// http://a.com/http://b.com
// http://http://a.com
// http://a.com|b
// http:///a.com
// http://
// http:// a.com
// http:/a.com
// http:a.com
// HTTP://a.com
// Http://a.com
// https://a.com
// httpſ://a.com?http://b.com
// httpſ://a.com
// xhttp://a.com
// _http://a.com
// 1http://a.com
// +http://a.com
// -http://a.com
// .http://a.com
// ſhttp://a.com
// Khttp://a.com
// éhttp://a.com
// $http://a.com
// /http://a.com
// :http://a.com
// http://a.com://http://b.com
// git+http://a.com
// http+http://a.com
// httphttp://a.com
// xmlns="http://a.com"
// XMLNS="http://a.com"
// xmlnſ="http://a.com"
// xmlns ="http://a.com"
// xmlns	= "http://a.com"
// xmlns:a="http://a.com"
// xmlns:a.b-c="http://a.com"
// xmlns:é𝒳="http://a.com"
// xmlns:$="http://a.com"
// xmlns:="http://a.com"
// xmlns::a="http://a.com"
// xmlns:a:b="http://a.com"
// a-xmlns="http://a.com"
// a.xmlns="http://a.com"
// a:xmlns="http://a.com"
// $xmlns="http://a.com"
// #xmlns="http://a.com"
// éxmlns="http://a.com"
// /xmlns="http://a.com"
// <xmlns="http://a.com"
// xmlns:xmlns="http://a.com"
// xmlnsa="http://a.com"
// xmlns"http://a.com"
// xmlns=="http://a.com"
// xmlns:a"http://a.com"
// ‍xmlns="http://a.com"
// xmlns:‍="http://a.com"
// xmlns='http://a.com'
// xmlns=http://a.com
// xmlns=\"http://a.com\"
// xmlns=\'http://a.com\'
// xmlns=\\"http://a.com"
// xmlns=\http://a.com
// xmlns=""http://a.com"
// xmlns=" http://a.com"
// xmlns=`http://a.com`
// http://www.w3.org/2000/svg
// http://www.w3.org/2000/svg/
// http://www.w3.org/2000/svg.
// http://www.w3.org/1999/XSL/Transform
// http://schemas.xmlsoap.org/wsdl/
// http://schemas.xmlsoap.org/wsdl
// http://www.w3.org/2001/04/xmldsig-more#a
// http://www.w3.org/2001/xmldsig#a
// http://www.w3.org/2001/04/xmldsig12#
// http://www.w3.org/2001/04/xmldsig
// http://www.w3.org/2001/04/xmldsig-filter#a
// http://www.w3.org/2001/xml-c14n11
// http://www.w3.org/ns/prov#
// http://www.w3.org/ns/prov
// http://www.w3.org/2005/xpath-functions/array#
// http://purl.org/dc/terms/a_b-c
// http://purl.org/dc/terms/é
// http://schemas.android.com/apk/res/com.a.b
// http://schemas.android.com/apk/res/com
// http://maven.apache.org/POM/4
// http://maven.apache.org/POM/4.0
// http://www.springframework.org/schema/a/b
// http://www.springframework.org/schema/
// http://json-schema.org/schema
// http://json-schema.org/draft-02/schema
// http://json-schema.org/draft-04/links#a
declare const port: string;
declare function run(...values: unknown[]): string;
export const values = [
	'http://a.com:80',
	"http://a.com:0080/path",
	`http://a.com:80`,
	`http://a.com:80${port}`,
	`${port}http://a.com:80`,
	`${port}http://a.com:80` + '81',
	'http://a.com:80' + '81',
	'http://a.com:80' + '/path',
	'http://a.com:80' + '?q',
	'http://a.com:80' + '#h',
	'http://a.com:80' + '',
	'http://a.com:80' + `/path`,
	'http://a.com:80' + `/${port}`,
	'http://a.com:80' + port,
	('http://a.com:80') + ('/path'),
	('http://a.com:80' as string) + ('/path' as string),
	(<string>'http://a.com:80') + port,
	'http://a.com:80' + '/a' + port,
	port + 'http://a.com:80',
	port + 'http://a.com:80' + '/path',
	run('http://a.com:80', '/path'),
	'http://a.com:80\u0038',
	'http://a.com:80\
8',
	'http://a.com:80 8',
	'http://a.com:80!@b.com',
	"http://a.com:80'@b.com",
	'http://a.com:80%41@b.com',
	'http://a.com:80%4@b.com',
	'http://a.com:80(',
	'http://a.com:80;a@b.com',
	'http://a.com:80,ſ\u212a@b.com',
	"'http://a.com:80'",
	"'http://a.com:80'@b.com",
	'"http://a.com:80"@b.com',
	['http://a.com:80','a@b.com'],
	{'http://a.com:80': 'a@b.com'},
	/http:\/\/a.com:80/,
	/[http://a.com:80]/,
];
// 'http://a.com:80'
// 'http://a.com:80'@
// `http://a.com:80` + '81'
/* http://a.com:80 */
/*http://a.com:80*/
/* http://a.com:80
 * http://a.com:80	*/
// 😀 http://a.com:80 é http://b.com
