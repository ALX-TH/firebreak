#!/sbin/sh
# What the light ring shows once TWRP has started on this Echo, in place of the kernel's own boot animation.
#
# The ring is twelve RGB LEDs behind an LP5036 at 0x31 on the first I2C bus. The kernel gives each a directory under
# /sys/class/leds, lp5036:ledmod_0 to lp5036:ledmod_11, with red, green and blue, a brightness over all three, and a
# trigger. The device tree names boot-anim as the trigger of each, and nothing in recovery took the ring over, so it
# cycled through that animation for as long as recovery ran. This takes it over: init starts it when adbd is ready, and
# again if it ends.
#
# The first word names the look and the second the colour, as red,green,blue from 0 to 255 each. TWRP's orange
# is the colour if none is given, and fill the look.
#   fill     the ring lights, one LED after another, and stays lit
#   breathe  the same, then the whole ring swells and fades, three seconds a breath
#   pulse    the whole ring, on for half a second and dark for one and a half
#   chase    a comet of three going round
#   off      dark, with the boot animation off
#
# Init starts this with its output on /dev/null, so what it says goes to a log as well: brownie-leds.log under $TMPDIR,
# which is /tmp as init leaves it. A shell by hand gets each message itself. adbd gives its shells a TMPDIR that
# recovery does not have, and where there is none, nothing is logged.
# The two variables are for a run on a computer, with a ring of files in place of the LEDs: init sets neither.
exec 3>&2
if [ -d "${TMPDIR:-/tmp}" ]; then
    exec >>"${TMPDIR:-/tmp}/brownie-leds.log" 2>&1
    logged=yes
fi
say() {
    echo "$1" >&3
    [ -n "${logged:-}" ] && echo "$1"
}


LEDS=${LEDS:-/sys/class/leds}
NUMBERS="0 1 2 3 4 5 6 7 8 9 10 11"
RED=255
GREEN=127
BLUE=0
# One breath, from dark to full and back, in steps short enough to read as smooth.
BREATH="0 1 2 4 6 9 12 16 20 25 31 37 45 53 62 72 84 96 110 124 140 157 176 196 216 238 255 238 216 196 176 157 140 124 110 96 84 72 62 53 45 37 31 25 20 16 12 9 6 4 2 1 0"

look=${1:-fill}
case $2 in
"") ;;
*,*,*)
    RED=${2%%,*}
    rest=${2#*,}
    GREEN=${rest%%,*}
    BLUE=${rest#*,}
    ;;
*)
    say "Not a colour: $2. Give red,green,blue."
    exit 1
    ;;
esac
case $look in
fill | breathe | pulse | chase | off) ;;
*)
    say "Unknown look: $look. Give fill, breathe, pulse, chase or off."
    exit 1
    ;;
esac

# The animation off, the colour set and the LED dark: twelve times over. An Echo with no such ring has nothing to show.
for n in $NUMBERS; do
    led=$LEDS/lp5036:ledmod_$n
    [ -d "$led" ] || exit 0
    echo none > "$led/trigger"
    echo 0 > "$led/brightness"
    echo "$RED" > "$led/red"
    echo "$GREEN" > "$led/green"
    echo "$BLUE" > "$led/blue"
done

# One brightness for all twelve.
ring() {
    for n in $NUMBERS; do
        echo "$1" > "$LEDS/lp5036:ledmod_$n/brightness"
    done
}

# The ring lights, one LED after another, four fifths of a second in all.
fill() {
    for n in $NUMBERS; do
        echo 255 > "$LEDS/lp5036:ledmod_$n/brightness"
        sleep 0.07
    done
}

# Every look runs for as long as recovery does, so init has nothing to start again.
case $look in
fill | breathe | pulse)
    fill
    ;;
esac
case $look in
off | fill)
    while :; do sleep 3600; done
    ;;
breathe)
    while :; do
        for level in $BREATH; do
            ring "$level"
            sleep 0.055
        done
    done
    ;;
pulse)
    while :; do
        ring 255
        sleep 0.5
        ring 0
        sleep 1.5
    done
    ;;
chase)
    while :; do
        for n in $NUMBERS; do
            echo 255 > "$LEDS/lp5036:ledmod_$n/brightness"
            echo 170 > "$LEDS/lp5036:ledmod_$((n == 0 ? 11 : n - 1))/brightness"
            echo 85 > "$LEDS/lp5036:ledmod_$((n == 0 ? 10 : n == 1 ? 11 : n - 2))/brightness"
            echo 0 > "$LEDS/lp5036:ledmod_$((n == 0 ? 9 : n == 1 ? 10 : n == 2 ? 11 : n - 3))/brightness"
            sleep 0.11
        done
    done
    ;;
esac
