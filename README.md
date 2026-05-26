# AudioForge

**Right-click any audio file in macOS Finder. ACX mastered. One click.**

Dual-pass loudness normalization, noise floor reduction, and format encoding tuned for ACX/Audible compliance. No DAW re-opens, no plugin tweaking, no guessing.

## The Problem

After bouncing a chapter from your DAW, you currently have to: re-import into a loudness analyzer, tweak compressor/limiter settings, re-bounce, re-check — sometimes 3-4 cycles before hitting ACX's strict requirements. AudioForge replaces that entire loop with a single right-click.

## What It Does

| Step | Process | Detail |
|------|---------|--------|
| 1 | Channel standardization | Force mono, 44.1kHz, 16-bit PCM |
| 2 | Noise reduction | SoX downward expansion (smooth, not gated) |
| 3 | Loudness analysis | FFmpeg loudnorm measurement pass |
| 4 | Loudness correction | Dual-pass loudnorm with linear=true |
| 5 | Format encoding | WAV (16-bit PCM) and/or MP3 (192kbps CBR) |
| 6 | Verification | Confirms output meets ACX spec |

## ACX Compliance Targets

| Parameter | ACX Requirement | AudioForge Target |
|-----------|----------------|-------------------|
| Integrated Loudness | -23 to -18 dB | **-20.0 LUFS** (center of range) |
| True Peak | ≤ -3.0 dBTP | **-3.1 dBTP** (0.1 dB headroom) |
| Noise Floor | ≤ -60 dB | **-65.0 dB** (5 dB cleaner) |
| Sample Rate | 44,100 Hz | **44,100 Hz** |
| Bit Depth | 16-bit minimum | **16-bit PCM** |
| MP3 Bitrate | 192 kbps CBR | **192 kbps CBR** |
| Channels | Mono | **Force mono** |

## Install

```bash
# Install dependencies first
brew install ffmpeg sox

# Then install AudioForge
git clone https://github.com/opera10r/AudioForge.git
cd AudioForge
./install.sh
```

The installer will open **System Settings** automatically. Toggle ON all 3 AudioForge actions under **Finder Extensions**, then press Enter to finish.

After that, right-click any audio file in Finder -> **Quick Actions** -> pick a format.

## Uninstall

```bash
cd AudioForge
./uninstall.sh
```

## Quick Actions

| Action | Output | Use Case |
|--------|--------|----------|
| Master to WAV | 16-bit PCM, 44.1kHz, mono | ACX/Audible upload |
| Master to MP3 | 192kbps CBR, no ID3 tags | Review copies, proofing |
| Master to Both | WAV + MP3 | Upload + review in one click |

Output files are saved next to the original with `_ACX_Master` suffix.

## CLI Usage

```bash
# Master a single file
audioforge wav chapter01.wav

# Master to both formats
audioforge both chapter01.wav

# Batch master
audioforge wav chapter01.wav chapter02.wav chapter03.wav

# Check status
audioforge status

# Activate license
audioforge activate <your_license_key>
```

## Supported Input Formats

WAV, MP3, AIFF, FLAC, M4A, OGG, Opus, WMA, ALAC, CAF, AU

## Pricing

- **Free**: 1 master per day
- **Unlimited**: [$1/month](https://buy.stripe.com/9B66oGfDs29GdmM4vA2cg0e)

To activate after purchase:

```bash
audioforge activate <your_license_key>
```

## Requirements

- macOS 13+ (Ventura or later)
- FFmpeg (`brew install ffmpeg`)
- SoX (`brew install sox`)

## License

MIT

---

Built by Raven's Gate Publishers LLC
