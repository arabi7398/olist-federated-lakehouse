import urllib.request
import json

url = "https://hub.docker.com/v2/repositories/bitnami/spark/tags/?page_size=20"
req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
resp = urllib.request.urlopen(req)
data = json.loads(resp.read())

print("Available tags:")
for t in data['results']:
    print(t['name'])
