#!/usr/bin/env bash
set -e
PUB_CACHE="${PUB_CACHE:-$HOME/.pub-cache}"
F="$PUB_CACHE/hosted/pub.dev/sqflite_sqlcipher-3.2.0/android/build.gradle"
if [ -f "$F" ]; then
  sed -i 's/    compileSdk = flutter.compileSdkVersion/    compileSdk = 35/' "$F"
  echo "patched sqflite_sqlcipher"
fi
F="$PUB_CACHE/hosted/pub.dev/flutter_webrtc-0.12.12+hotfix.1/android/src/main/java/com/cloudwebrtc/webrtc/SurfaceTextureRenderer.java"
if [ -f "$F" ]; then
  sed -i 's/public void onSurfaceAvailable()/public void onSurfaceCreated()/' "$F"
  echo "patched flutter_webrtc"
fi
echo "done"
