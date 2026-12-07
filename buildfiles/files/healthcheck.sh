#!/bin/bash

timeout 5s python3 -u - <<'PY'
import json
import os
import ssl
import sys
from contextlib import closing
from http.client import HTTPConnection, HTTPException, HTTPSConnection


def fetch(scheme, path):
    if scheme == "https":
        # The local listener may use a self-signed certificate or a public hostname.
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
        context.check_hostname = False
        context.verify_mode = ssl.CERT_NONE
        connection = HTTPSConnection("localhost", 8073, timeout=1, context=context)
    else:
        connection = HTTPConnection("localhost", 8073, timeout=1)

    with closing(connection):
        connection.request("GET", path)
        with connection.getresponse() as response:
            if response.status != 200:
                raise HTTPException(f"{path} returned HTTP {response.status}")
            return response.read()


def check_web():
    print("Checking OWRX port (8073)...", end="")
    errors = []
    for scheme in ("http", "https"):
        try:
            fetch(scheme, "/metrics")
        except (OSError, HTTPException) as error:
            errors.append(f"{scheme.upper()} ({error})")
        else:
            print(f" ok ({scheme.upper()})")
            break
    else:
        print(f" not ok ({', '.join(errors)})")
        return 1

    print("Checking for SDR devices...", end="")
    try:
        expected = int(os.environ.get("HEALTHCHECK_SDR_DEVICES") or "0")
    except ValueError:
        print(" not ok (HEALTHCHECK_SDR_DEVICES must be an integer)")
        return 1

    if expected <= 0:
        print(" (HEALTHCHECK_SDR_DEVICES not set or <= 0) ok")
        return 0

    try:
        sources = json.loads(fetch(scheme, "/status.json"))["sdrs"]
        if not isinstance(sources, list):
            raise ValueError("sdrs must be an array")
    except (OSError, HTTPException, ValueError, KeyError, TypeError) as error:
        print(f" not ok ({error})")
        return 1

    found = len(sources)
    matches = found == expected
    print(f" found {found}, expected {expected}... {'ok' if matches else 'not ok'}")
    return 0 if matches else 1


sys.exit(check_web())
PY
ret=$?
(( ret == 124 )) && echo " timed out"

while read -r VENDOR PRODUCT WANTED; do
  if test -z "$VENDOR$PRODUCT$WANTED"; then
    continue
  else
    echo -n "Looking for $WANTED USB device(s) with ID $VENDOR:$PRODUCT..."
    found=$(lsusb -d $VENDOR:$PRODUCT | wc -l)
    echo -n " found: $found..."
    if (( $found < $WANTED )); then
      echo -n " not"
      ret=1
    fi
    echo " ok"
  fi
done << EOT
$(env | sed -En 's|HEALTHCHECK_USB_([0-9a-fA-F]+)_([0-9a-fA-F]+)=([0-9]+)|\1 \2 \3|p')
EOT

(( $ret > 0 )) && exit 1
exit 0

