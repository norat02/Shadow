#!/usr/bin/env python3
"""Reference ShadowChat bot (Python)."""
import argparse
import base64
import json
import os
import uuid
from datetime import datetime

from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey, X25519PublicKey
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey, Ed25519PublicKey
from cryptography.hazmat.primitives.kdf.hkdf import HKDF
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.ciphers.aead import AESGCM


def b64(b):
    return base64.b64encode(b).decode("ascii")


def ub64(s):
    return base64.b64decode(s)


def derive_conv_key(shared_secret, conversation_id):
    hkdf = HKDF(algorithm=hashes.SHA256(), length=32, salt=b"", info=conversation_id.encode())
    return hkdf.derive(shared_secret)


def shared_secret(my_priv_b64, peer_pub_b64):
    priv = X25519PrivateKey.from_private_bytes(ub64(my_priv_b64))
    pub = X25519PublicKey.from_public_bytes(ub64(peer_pub_b64))
    return priv.exchange(pub)


def sign(priv_b64, msg):
    priv = Ed25519PrivateKey.from_private_bytes(ub64(priv_b64))
    return b64(priv.sign(msg))


def verify(pub_b64, msg, sig_b64):
    try:
        pub = Ed25519PublicKey.from_public_bytes(ub64(pub_b64))
        pub.verify(ub64(sig_b64), msg)
        return True
    except Exception:
        return False


def aes_encrypt(key, plaintext):
    aes = AESGCM(key)
    nonce = os.urandom(12)
    ct = aes.encrypt(nonce, plaintext, None)
    cipher = ct[:-16]
    mac = ct[-16:]
    return b64(cipher), b64(nonce), b64(mac)


def aes_decrypt(key, cipher_b64, nonce_b64, mac_b64):
    aes = AESGCM(key)
    ct = ub64(cipher_b64) + ub64(mac_b64)
    return aes.decrypt(ub64(nonce_b64), ct, None)


def make_text_env(conv_id, from_id, to_id, text, key, counter, priv_ed):
    msg_id = str(uuid.uuid4())
    c, n, m = aes_encrypt(key, text.encode())
    sig_payload = f"{conv_id}|{counter}|{c}".encode()
    sig = sign(priv_ed, sig_payload)
    return {
        "v": 1,
        "id": msg_id,
        "conv": conv_id,
        "from": from_id,
        "to": to_id,
        "type": "text",
        "ts": int(datetime.now().timestamp() * 1000),
        "counter": counter,
        "c": c,
        "n": n,
        "m": m,
        "sig": sig,
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--token", default="bot_token.json")
    ap.add_argument("--demo", action="store_true")
    args = ap.parse_args()

    with open(args.token) as f:
        tok = json.load(f)

    if args.demo:
        peer_x_priv = X25519PrivateKey.generate()
        peer_x_pub = peer_x_priv.public_key().public_bytes_raw()
        ss = shared_secret(tok["x25519PrivateKey"], b64(peer_x_pub))
        conv_id = "conv_demo"
        key = derive_conv_key(ss, conv_id)
        env = make_text_env(conv_id, tok["id"], "peer", "Xin chao tu bot", key, 1, tok["ed25519PrivateKey"])
        sp = f"{env['conv']}|{env['counter']}|{env['c']}".encode()
        ok = verify(tok["ed25519PublicKey"], sp, env["sig"])
        pt = aes_decrypt(key, env["c"], env["n"], env["m"]).decode()
        print("demo message:", pt)
        print("signature ok:", ok)
        print("env:", json.dumps(env, indent=2))
        return

    print("Bot identity:", tok["id"], tok["name"])
    print("X25519 pub:", tok["x25519PublicKey"])
    print("Ed25519 pub:", tok["ed25519PublicKey"])
    print()
    print("Bot ready. WebRTC transport not implemented in this reference.")
    print("Use --demo to verify crypto. Integrate aiortc/node-webrtc for transport.")


if __name__ == "__main__":
    main()
