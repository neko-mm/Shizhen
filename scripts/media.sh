#!/bin/bash
set -euo pipefail
export MACOSX_DEPLOYMENT_TARGET=15.0
cd work/ffmpeg-9.1
./configure --disable-autodetect --disable-network --disable-doc --disable-debug --disable-everything --disable-ffplay --disable-iconv --disable-avdevice --disable-static --enable-shared --install-name-dir=@loader_path/../lib --enable-protocol=file,pipe --enable-muxer=mp4,mov,matroska,webm,adts,mpegts,null --enable-demuxer=mov,matroska,mpegts,aac,mp3,h264,hevc --enable-parser=h264,hevc,aac,mpegaudio,av1,vp9 --enable-bsf=aac_adtstoasc,h264_mp4toannexb,hevc_mp4toannexb --enable-decoder=h264,hevc,aac,mp3,opus,vp9 --enable-zlib
make -j4 ffmpeg ffprobe
