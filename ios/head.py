"""mitmproxy addon, for the test phones only: version 1.11.0 sends the web manifest and the app's tags in the page's <body>, where phones ignore
them. The next version sends them in <head>; this moves them there so the pictures show that. Nothing else on the page changes."""
import re
TAGS = re.compile(r'<title>[^<]*</title>|<link rel="(?:manifest|icon|apple-touch-icon)"[^>]*>|<meta name="(?:mobile-web-app-capable|apple-mobile-web-app-[a-z-]+)"[^>]*>')


def fix(html):
    head, end, body = html.partition('</head>')
    found = TAGS.findall(body)
    return head + ''.join(found) + end + TAGS.sub('', body) if found else html


def response(flow):
    r = flow.response
    if flow.request.pretty_host == 'carimakanhalal.com' and 'text/html' in r.headers.get('content-type', ''):
        new = fix(r.text)
        open('/tmp/shots/proxy.txt', 'a').write(f'{"moved" if new != r.text else "as it was"} {flow.request.path}\n')
        r.text = new
