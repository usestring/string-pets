#!/bin/bash
# Build a universal (arm64 + x86_64) dist/StringPets.app with String Cat .icns and ad-hoc signature.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN="${BIN:-build/StringPets}"
[ -x "$BIN" ] || make app
APP=dist/StringPets.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/StringPets"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>String Pets</string>
  <key>CFBundleDisplayName</key><string>String Pets</string>
  <key>CFBundleIdentifier</key><string>ai.string.pets</string>
  <key>CFBundleExecutable</key><string>StringPets</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>11.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST

# Icon: render the real String Cat idle[0] sprite (tight crop, centered, nearest-neighbour) via a tiny ObjC helper.
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/icon.m" <<'OBJC'
#import <Cocoa/Cocoa.h>
#include "sprites_core_team.h"
int main(int argc, char **argv) {
  (void)argc; int px = atoi(argv[1]);
  const PetSpriteData *S = &g_sprite_string_cat;
  const uint8_t *f = S->frames[PET_ANIM_IDLE][0];
  int W = S->width, H = S->height, minX = W, minY = H, maxX = -1, maxY = -1;
  for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
    uint8_t i = f[y*W+x] & 0x0F;
    if (i && S->palette[i].a > 0) { if (x<minX) minX=x; if (x>maxX) maxX=x; if (y<minY) minY=y; if (y>maxY) maxY=y; } }
  if (maxX < 0) return 1;
  int bw = maxX-minX+1, bh = maxY-minY+1;
  double lim = px * 0.84;
  int s = (int)(lim / (bw > bh ? bw : bh));
  int drawW, drawH;
  if (s >= 1) { drawW = bw*s; drawH = bh*s; }
  else { /* tiny sizes: proportional nearest-neighbour sampling */
    double k = lim / (bw > bh ? bw : bh);
    drawW = (int)(bw*k); drawH = (int)(bh*k); if (drawW<1) drawW=1; if (drawH<1) drawH=1; }
  int ox = (px-drawW)/2, oy = (px-drawH)/2;
  NSBitmapImageRep *r = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:px pixelsHigh:px bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:px*4 bitsPerPixel:32];
  unsigned char *d = r.bitmapData; memset(d, 0, (size_t)px*px*4);
  for (int y = 0; y < drawH; y++) for (int x = 0; x < drawW; x++) {
    int sx = minX + (x*bw)/drawW, sy = minY + (y*bh)/drawH;
    uint8_t i = f[sy*W+sx] & 0x0F; if (!i) continue;
    PetRGBA c = S->palette[i]; if (!c.a) continue;
    unsigned char *p = d + ((oy+y)*px + ox+x)*4;
    p[0] = (unsigned char)((c.r*c.a)/255); p[1] = (unsigned char)((c.g*c.a)/255); p[2] = (unsigned char)((c.b*c.a)/255); p[3] = c.a; }
  [[r representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@(argv[2]) atomically:YES];
  return 0; }
OBJC
clang -Isrc -fobjc-arc -framework Cocoa "$TMP/icon.m" src/sprites_core_team.c -o "$TMP/icon"
ICONSET="$TMP/AppIcon.iconset"; mkdir -p "$ICONSET"
for sz in 16 32 128 256 512; do
  "$TMP/icon" "$sz" "$ICONSET/icon_${sz}x${sz}.png"
  "$TMP/icon" $((sz * 2)) "$ICONSET/icon_${sz}x${sz}@2x.png"
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

codesign --force --deep --sign - "$APP"
codesign --verify --verbose=1 "$APP"
lipo -archs "$APP/Contents/MacOS/StringPets"
du -sh "$APP"
echo "Packaged $APP"
