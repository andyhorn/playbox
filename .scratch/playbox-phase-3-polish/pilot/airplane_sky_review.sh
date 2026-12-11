#!/usr/bin/env bash
# Builds the 04c part 2 review sheet. Run from pilot/. Output: airplane_sky_review_{day,night,images}.png
set -euo pipefail
P=processed
T=$(mktemp -d)
dim() { # $1 in, $2 out, $3 r $4 g $5 b factors
  magick "$1" -channel R -evaluate multiply "$3" -channel G -evaluate multiply "$4" -channel B -evaluate multiply "$5" +channel "$2"
}
scene() { # $1 night(0/1) $2 out
  local n=$1
  magick $P/airplane_sky_backdrop.png -resize 1366x1024! $T/sky.png
  # hills: one 1366 stage-wide window of the mirrored strip, at scroll 0
  for h in far:720 near:850; do
    k=${h%%:*}; y=${h##*:}
    magick $P/airplane_sky_hills_$k.png -crop 1366x+0+0 +repage $T/h_$k.png
    echo $y > $T/y_$k
  done
  if [ "$n" = 1 ]; then
    dim $T/sky.png $T/sky.png 0.2902 0.3529 0.4784
    dim $T/h_far.png $T/h_far.png 0.2902 0.3529 0.4784
    dim $T/h_near.png $T/h_near.png 0.2902 0.3529 0.4784
  fi
  magick $P/sky_sun.png -resize 150x $T/sun.png
  magick $P/sky_cloud_1.png -resize 167x112 $T/c1.png
  magick $P/sky_cloud_2.png -resize 167x112 $T/c2.png
  magick $P/sky_star.png -resize 96x96 $T/star.png
  magick $P/sky_ribbon.png -resize 120x186 $T/rib.png
  if [ "$n" = 1 ]; then for f in c1 c2 star rib; do dim $T/$f.png $T/$f.png 0.4824 0.5490 0.6588; done; fi
  local args=($T/sky.png)
  [ "$n" = 0 ] && args+=($T/sun.png -geometry +255+95 -composite)
  args+=($T/h_far.png -geometry +0+$(cat $T/y_far) -composite)
  args+=($T/h_near.png -geometry +0+$(cat $T/y_near) -composite)
  args+=($T/c1.png -geometry +280+420 -composite $T/c2.png -geometry +860+600 -composite)
  args+=($T/c1.png -geometry +520+660 -composite)
  args+=($T/star.png -geometry +700+300 -composite $T/rib.png -geometry +1000+380 -composite)
  magick "${args[@]}" -crop 1366x1024+0+0 +repage "$2"
}
scene 0 $T/day.png; scene 1 $T/night.png
magick $T/day.png airplane_sky_review_day.png
magick $T/night.png airplane_sky_review_night.png
# individual images on a blue-grey so rims and holes show
cell() { magick "$1" -background '#9db7c9' -alpha remove -alpha off -resize "$2" -gravity center -extent "$2" ; }
magick \( $(echo) \( $P/sky_sun.png -background '#9db7c9' -alpha remove -resize 300x300 \) \
  \( $P/sky_star.png -background '#9db7c9' -alpha remove -resize 300x300 \) \
  \( $P/sky_cloud_1.png -background '#9db7c9' -alpha remove -resize 450x \) \
  \( $P/sky_cloud_2.png -background '#9db7c9' -alpha remove -resize 450x \) \
  \( $P/sky_ribbon.png -background '#9db7c9' -alpha remove -resize x400 \) \
  -gravity center -background '#9db7c9' +append \) \( \
  \( $P/airplane_sky_hills_far.png -background '#d9ecf6' -alpha remove -resize 1300x \) \
  \( $P/airplane_sky_hills_near.png -background '#d9ecf6' -alpha remove -resize 1300x \) -background '#ffffff' -append \) \
  -gravity center -background white -append airplane_sky_review_images.png
rm -rf $T
