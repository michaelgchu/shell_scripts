#!/usr/bin/env bash
SCRIPTNAME='YouTube Console Listener'
LAST_UPDATED='2026-12-27'
SCRIPT_AUTHOR="Michael G Chu, https://github.com/michaelgchu/ + LLM"

set -eo pipefail

# -------------------------------
# "Constants", Globals / Defaults
# -------------------------------

# (Audio) Format to specify for streaming. Run yt-dlp with --list-formats to see all possibilities
# ex. "bestaudio/best" = best audio format
format=233 # 233 = Default, low audio-only (for YouTube, anyway)

Usage() {
	cat << EOM
Usage: $0 <URL>

A partially vibe-coded script to listen to a (YouTube) music video with a *very basic* keyboard UI.
 
Streams the audio channel of a YouTube video directly into a headless media player.
You get a basic pause/play interface and ability to control volume.

It does not work with playlists.
 
Requires: yt-dlp for streaming; ffplay for audio playback; pactl for volume control.
 
EOM
}

if [[ ! "$1" =~ ^https?:// ]]; then
    Usage
	exit 0
fi

# Test for required tools
hash yt-dlp || { echo 'yt-dlp is required for streaming. Try installing via standard Linux package or pip.'; exit 1; }
hash ffplay || { echo 'ffplay is required for playback. Try installing via Linux package "ffmpeg".'; exit 1; }
hash pactl  || { echo 'pactl is required for volume control. Try installing via Linux package "pulseaudio-utils".'; exit 1; }

# Temporary File Workaround
# `--paths temp:/tmp` is supposed to get yt-dlp to use that location for temporary files (ex. '--Frag5'). It doesn't.
# So, to prevent unwanted writes to a real disk, change directory into a RAM disk if one is present.
available=$(df --output=source,size,target | grep --perl-regexp '^tmpfs\s' | sort --numeric-sort --reverse --field-separator=' ' --key=2)
if [ -n "$available" ] ; then
	# this system has a "tmpfs" file system. Grab the mount point and enter it
	folderRD=$(echo "$available" | head -1 | awk '{ print $3 }' )
	test -n "$folderRD" && cd "$folderRD"
fi


# Start yt-dlp feeding ffplay, and send it all to background.
# Video title & duration get displayed through stderr, which is filtered to
# prevent seeing yt-dlp's common "Broken pipe" message on quitting.
yt-dlp \
	--print-to-file "Title: %(title)s"              /dev/stderr \
	--print-to-file "Duration: %(duration_string)s" /dev/stderr \
	2> >( grep --invert-match 'Broken pipe' >/dev/stderr ) \
	--quiet --no-warnings \
	--no-playlist --abort-on-error --flat-playlist \
	--format "$format" -o - "$1" \
	|
ffplay -nodisp -autoexit -loglevel warning - &

# Capture the PID of ffplay so we can send controlling signals to it
player_pid=$!

# It's a trap! (To clean up nicely)
cleanup() {
	echo 'Waiting for the background processes to finish ...'
	kill "$player_pid" 2>/dev/null || true
	wait
}
trap cleanup EXIT INT TERM

# UDF to get the current PulseAudio volume.
getVol() {
	pactl list sinks | grep -P '^\s+Volume:' | grep -Po '\d+%' | head -1
}

# Establishing some ANSI control character sequences for Bold formatting
BOn="\e[1m"
BOff="\e[22m"

echo -e "Controls: ${BOn}SPACE${BOff} = pause/resume | ${BOn}[${BOff} / ${BOn}]${BOff} = decrease/increase volume | ${BOn}q${BOff} = quit\n"

# The Main Loop that runs While the process still exists / can be signalled:
paused=0
while kill -0 "$player_pid" 2>/dev/null; do
	# Read a single keystroke in raw silent mode
	IFS= read -rsn1 key || break
	case "$key" in
		" ")
			if (( paused )); then
				kill -CONT "$player_pid" ; paused=0 ; printf "\rPlaying...       \r"
			else
				kill -STOP "$player_pid" ; paused=1 ; printf "\rPaused           \r"
			fi
			;;
		'[') pactl set-sink-volume @DEFAULT_SINK@ -5% ; printf "\r%4s             \r" $(getVol);;
		']') pactl set-sink-volume @DEFAULT_SINK@ +5% ; printf "\r%4s             \r" $(getVol);;
		q|Q) break ;;
	esac
done

#EOF
