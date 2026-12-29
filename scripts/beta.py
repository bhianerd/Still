"""Submit an already-processed Still build to TestFlight beta review."""
import json
import os
import time
import urllib.error
import urllib.request
from pathlib import Path

import jwt

number = os.environ['BUILD_NUMBER']
if not number.isdecimal():
    raise SystemExit('Use a numeric build number.')
now = int(time.time())
token = jwt.encode(
    {'iss': os.environ['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 600, 'aud': 'appstoreconnect-v1'},
    os.environ['ASC_KEY'], algorithm='ES256', headers={'kid': os.environ['ASC_KEY_ID']})

def request(path, data=None, method=None):
    body = json.dumps({'data': data}).encode() if data else None
    req = urllib.request.Request('https://api.appstoreconnect.apple.com/v1/' + path,
                                 data=body, method=method,
                                 headers={'Authorization': 'Bearer ' + token, 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=45) as response:
            raw = response.read()
            return json.loads(raw)['data'] if raw else None
    except urllib.error.HTTPError as error:
        details = json.loads(error.read())['errors']
        raise SystemExit('; '.join(e.get('detail', e['title']) for e in details)) from None

def only(items, label):
    if len(items) != 1:
        raise SystemExit('Expected one ' + label + '. Check App Store Connect before retrying.')
    return items[0]

app = only(request('apps?filter[bundleId]=com.abhi.stilldesk'), 'Still app')['id']
build = only([b for b in request(f'builds?filter[app]={app}&filter[version]={number}&limit=200')
              if b['attributes']['version'] == number], 'matching build')
if build['attributes']['processingState'] != 'VALID':
    raise SystemExit('Build is not valid yet. Check Apple processing status.')
bid = build['id']
ref = {'type': 'builds', 'id': bid}
relation = {'build': {'data': ref}}
group = only([g for g in request(f'apps/{app}/betaGroups') if g['attributes']['name'] == 'Friends'
              and not g['attributes']['isInternalGroup'] and g['attributes']['publicLinkEnabled']], 'public Friends group')
gid = group['id']
notes = Path('CHANGELOG.md').read_text().split('## ')[1].split('\n', 1)[1].strip()
if not request(f'builds/{bid}/betaBuildLocalizations'):
    request('betaBuildLocalizations', {'type': 'betaBuildLocalizations', 'relationships': relation,
                                      'attributes': {'locale': 'en-US', 'whatsNew': notes}})
if not any(g['id'] == gid for g in request(f'builds/{bid}/betaGroups')):
    request(f'betaGroups/{gid}/relationships/builds', [ref])
state = request(f'builds/{bid}/buildBetaDetail')['attributes']['externalBuildState']
if state == 'READY_FOR_BETA_SUBMISSION':
    state = request('betaAppReviewSubmissions', {'type': 'betaAppReviewSubmissions',
                                               'relationships': relation})['attributes']['betaReviewState']
print('External beta:', state, group['attributes']['publicLink'])
if state not in ('WAITING_FOR_BETA_REVIEW', 'IN_BETA_REVIEW', 'BETA_APPROVED', 'IN_BETA_TESTING',
                 'WAITING_FOR_REVIEW', 'IN_REVIEW', 'APPROVED', 'READY_FOR_BETA_TESTING'):
    raise SystemExit('Check the external testing status in App Store Connect.')
