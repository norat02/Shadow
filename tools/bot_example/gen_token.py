#!/usr/bin/env python3
"""Generate a ShadowChat bot identity token."""
import argparse
import base64
import json
import uuid

from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey


def b64(b):
    return base64.b64encode(b).decode("ascii")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", default="Bot")
    ap.add_argument("--out", default="bot_token.json")
    args = ap.parse_args()

    xpriv = X25519PrivateKey.generate()
    epriv = Ed25519PrivateKey.generate()

    token = {
        "id": str(uuid.uuid4()),
        "name": args.name,
        "x25519PrivateKey": b64(xpriv.private_bytes_raw()),
        "x25519PublicKey": b64(xpriv.public_key().public_bytes_raw()),
        "ed25519PrivateKey": b64(epriv.private_bytes_raw()),
        "ed25519PublicKey": b64(epriv.public_key().public_bytes_raw()),
    }

    with open(args.out, "w") as f:
        json.dump(token, f, indent=2)
    print("Bot token written to", args.out)
    print("Public identity bundle (share with users):")
    print(json.dumps({
        "id": token["id"],
        "name": token["name"],
        "ed25519PublicKey": token["ed25519PublicKey"],
        "x25519PublicKey": token["x25519PublicKey"],
    }, indent=2))


if __name__ == "__main__":
    main()
