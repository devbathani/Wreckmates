#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/Music game/assets/music
for track in "90 CopperCoast" "96 NightSignal"; do
  n=${track%% *}
  name=${track#* }
  ffmpeg -v error -y -i .tools/v3/music-${n}s*.wav -af "afade=t=in:d=0.12,afade=t=out:st=$((n-2)):d=2" "build/Music/$name.wav"
  ffmpeg -v error -y -i "build/Music/$name.wav" -codec:a libmp3lame -q:a 2 "game/assets/music/$name.mp3"
done
fx=game/assets/fx
# Use the rounded drum transient in the final second of the effects recording.
ffmpeg -v error -y -ss 12.84 -i .tools/v3/music-14s*.wav -t 0.52 -ac 1 -af "highpass=f=60,lowpass=f=1350,afade=t=out:st=0.19:d=0.31" "$fx/count.wav"
ffmpeg -v error -y -i "$fx/bang.wav" -i .tools/v3/music-14s*.wav -filter_complex "[0:a]asetrate=36000,aresample=48000,lowpass=f=2350[rumble];[1:a]atrim=start=12.84,asetpts=PTS-STARTPTS,lowpass=f=430[body];[rumble][body]amix=inputs=2:weights='1 0.62':normalize=0,alimiter=limit=0.8,afade=t=in:d=0.025,afade=t=out:st=0.89:d=0.87" -ac 1 "$fx/blast.wav"
