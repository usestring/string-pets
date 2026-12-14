#!/bin/bash
# Build a universal (arm64 + x86_64) dist/StringPets.app with pixel-cat .icns and ad-hoc signature.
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

# Pixel-cat icon: render 16x16 bitmap with nearest-neighbour scaling via a tiny ObjC helper.
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/icon.m" <<'OBJC'
#import <Cocoa/Cocoa.h>
static const char *g[16] = {
 "................","................","..#.........#...","..##.......##...",
 "..#p#.....#p#...","..###########...","..#wy##..#yw#...","..#.##w#.##w#...",
 "..####www####...","..####wpw####...","...#########....","...##wwwww##..#.",
 "...#########.b#.","...#w#...#w##b..","...#w#...#w#....","................"};
int main(int argc, char **argv) {
  (void)argc; int px = atoi(argv[1]); int s = px / 16;
  NSBitmapImageRep *r = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:px pixelsHigh:px bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:px*4 bitsPerPixel:32];
  unsigned char *d = r.bitmapData; memset(d, 0, (size_t)px*px*4);
  for (int y=0;y<16;y++) for (int x=0;x<16;x++) { char c=g[y][x]; unsigned char R,G,B;
    if (c=='#'){R=20;G=25;B=38;} else if(c=='w'){R=244;G=247;B=252;} else if(c=='y'){R=46;G=151;B=250;}
    else if(c=='p'){R=242;G=160;B=180;} else if(c=='b'){R=6;G=71;B=212;} else continue;
    for(int yy=0;yy<s;yy++) for(int xx=0;xx<s;xx++){unsigned char*p=d+((y*s+yy)*px+x*s+xx)*4;p[0]=R;p[1]=G;p[2]=B;p[3]=255;} }
  [[r representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@(argv[2]) atomically:YES];
  return 0; }
OBJC
clang -fobjc-arc -framework Cocoa "$TMP/icon.m" -o "$TMP/icon"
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
