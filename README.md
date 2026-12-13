# ffmpeg-builds

The FFmpeg that the [clayzo](https://www.npmjs.com/package/clayzo) CLI exports video with, built from source for five platforms and published to npm as one package per platform:

| Package | Platform |
| --- | --- |
| `@clayzo/ffmpeg-darwin-arm64` | macOS on Apple Silicon (11 and later) |
| `@clayzo/ffmpeg-darwin-x64` | macOS on Intel (11 and later) |
| `@clayzo/ffmpeg-linux-x64` | Linux on x64, fully static (any distribution, glibc or musl) |
| `@clayzo/ffmpeg-linux-arm64` | Linux on arm64, fully static |
| `@clayzo/ffmpeg-win32-x64` | Windows on x64 |

clayzo lists all five as optional dependencies, and the package manager installs only the one that matches the machine. Nothing runs at install time and nothing is downloaded outside the package manager.

## What is in the binary

Only what clayzo's exports use:

- FFmpeg with the `ffmpeg` command-line tool; no `ffprobe`, `ffplay`, devices or network protocols
- x264 for H.264 (mp4), libvpx for VP9 with alpha (webm), libwebp for animated WebP with alpha, FFmpeg's own ProRes 4444 (mov) and GIF encoders
- On both macOS targets, H.264 encoding through Apple's built-in VideoToolbox framework. No extra package or driver is installed. The CLI can probe the encoder and use x264 if hardware is unavailable.
- On Windows, `h264_mf` loads Media Foundation at runtime. Clayzo requests hardware explicitly with `-hw_encoding 1`.
- On Linux, the package also includes `ffmpeg-vaapi` for H.264 MP4 encoding with AAC audio. Only this companion needs glibc, libva, a VAAPI driver with H.264 encoding and access to the render device. The main static binary still handles software encoding, decoding and verification without those dependencies.
- sound for the videos: FFmpeg's own AAC encoder (mp4), libopus (webm) and 24-bit PCM (mov)
- the decoders, demuxers and parsers that read those files back, which is how clayzo verifies an export
- the decoders and demuxers for the audio files a document uses (WAV, AIFF, MP3, AAC and M4A, Ogg Vorbis and Opus, FLAC, WebM), which clayzo reads to mix a soundtrack
- the decoders for footage a document plays (H.264, HEVC, VP8, VP9, AV1 through dav1d, ProRes; 8- and 10-bit), and the filters clayzo conforms a clip for the web with: `fps` for a constant rate, and `lut3d` for HDR (HLG, PQ) to SDR through a LUT clayzo computes
- raw frames and samples in over a pipe, files and pipes out

System libraries are not autodetected. The Linux VAAPI companion is separate so that missing GPU libraries cannot prevent the main binary from starting.

## Sources and verification

`sources.txt` pins every source by URL and sha256. `fetch-sources.sh` refuses a file whose checksum differs, and checks FFmpeg's tarball against FFmpeg's release signature, made with the key in `keys/` and pinned by fingerprint (`FCF9 86EA 15E6 E293 A564 4F10 B432 2F04 D676 58D8`). When pinned, each source was also checked against Homebrew's formula: the same checksum for FFmpeg, libvpx, libwebp and libopus, and the same commit for x264. dav1d's is VideoLAN's release tarball, matching the sha256 VideoLAN publishes beside it.

The build container images are pinned by digest, and the workflow's actions by commit. Every build runs `smoke-test.sh`: each export format is encoded with clayzo's own arguments, decoded back and counted; each footage codec in `fixtures/` (six-frame clips made with another ffmpeg, since this one encodes none of them) is decoded; an HLG clip is conformed to SDR H.264; and the license is checked to be redistributable. Windows builds are tested on Windows.

## Building

```sh
./fetch-sources.sh downloads
FFMPEG_DOWNLOADS=$PWD/downloads ./build.sh darwin-arm64 work   # on macOS; darwin-x64 cross-compiles
./smoke-test.sh work/out/darwin-arm64/ffmpeg
```

Linux and Windows build in the containers under `docker/`, as `.github/workflows/build.yml` shows.

For Linux, build the main binary in Alpine, then run `./build.sh linux-x64 work vaapi` (or `linux-arm64`) in the Debian VAAPI image with the same verified downloads and output directory. Run `bash smoke-hardware.sh work/out/linux-x64/ffmpeg-vaapi` in that image or `bash smoke-hardware.sh build/ffmpeg.exe` on Windows. Set `REQUIRE_HARDWARE=1` on a GPU host to require a working encoder, not just a compiled backend.

On macOS the smoke test requires the encoder to be compiled in and checks that all dynamic libraries come from the OS. It runs the CLI's VideoToolbox probe and round-trips an MP4 when hardware is available. Set `REQUIRE_VIDEOTOOLBOX=1` on a physical Mac to fail if the probe fails; hosted VMs may not expose a video encoder.

## Releasing

Publishing the Clayzo CLI does not trigger this workflow. Release these packages first, verify all five versions on npm, then update the optional dependency pins in the Clayzo root and CLI manifests and refresh the lockfile before releasing the CLI.

Push a tag `vX.Y.Z`. The workflow builds and tests every target, creates a GitHub release with the five binaries, the exact FFmpeg, x264, libvpx, libwebp, libopus and dav1d sources, and `SHA256SUMS`, then publishes the five npm packages at `X.Y.Z` with provenance. It needs an `NPM_TOKEN` secret that can publish to the `@clayzo` scope.

## License

The binaries are licensed under the GNU General Public License, version 2 or (at your option) any later version, because they include x264. FFmpeg is LGPL-2.1-or-later on its own, x264 is GPL-2.0-or-later, libvpx, libwebp and libopus are BSD-3-Clause, and dav1d is BSD-2-Clause. The scripts in this repository are released under the same license, in `LICENSE`. Each GitHub release carries the complete corresponding source for its binaries.
