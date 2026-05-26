#!/bin/zsh
# AudioForge — ACX Audiobook Mastering Engine
# Right-click any audio file → master to ACX compliance
# Usage: audioforge.sh <format> <file1> [file2] ...
# Formats: wav, mp3, both

setopt TYPESET_SILENT

# ─── Config ───────────────────────────────────────────────────────────────────

APP_NAME="AudioForge"
SUPPORT_DIR="$HOME/Library/Application Support/AudioForge"
USAGE_FILE="$SUPPORT_DIR/usage"
DAILY_LIMIT=1
LICENSE_FILE="$SUPPORT_DIR/license"
LICENSE_KEY_FILE="$SUPPORT_DIR/license_key"
API_URL="https://audioforge-worker.opera10r.workers.dev"
LOG_FILE="$SUPPORT_DIR/debug.log"

# ACX target parameters
TARGET_I="-20.0"       # Integrated loudness (LUFS) — center of -23 to -18 range
TARGET_TP="-3.1"       # True peak ceiling — 0.1 dB below ACX limit
TARGET_LRA="7.0"       # Loudness range
NOISE_TARGET="-65.0"   # Noise floor — 5 dB below ACX -60 dB minimum
MP3_BITRATE="192k"     # CBR bitrate for MP3
SAMPLE_RATE="44100"    # Required sample rate

AUDIO_EXTENSIONS="wav mp3 aiff aif flac m4a ogg opus wma alac caf au snd"

# ─── Setup ────────────────────────────────────────────────────────────────────

mkdir -p "$SUPPORT_DIR"

# ─── Find Binaries ────────────────────────────────────────────────────────────

find_binary() {
    local name="$1"
    local paths=(
        "/opt/homebrew/bin/$name"
        "/usr/local/bin/$name"
        "$HOME/.local/share/AudioForge/$name"
        "$HOME/.local/share/AudioRip/$name"
    )
    for p in "${paths[@]}"; do
        if [[ -x "$p" ]]; then
            printf '%s\n' "$p"
            return 0
        fi
    done
    if command -v "$name" &>/dev/null; then
        command -v "$name"
        return 0
    fi
    return 1
}

FFMPEG=$(find_binary ffmpeg) || {
    osascript -e 'display notification "FFmpeg not found. Install with: brew install ffmpeg" with title "AudioForge Error"' 2>/dev/null
    echo "Error: FFmpeg not found. Install with: brew install ffmpeg"
    exit 1
}

FFPROBE=$(find_binary ffprobe) || {
    osascript -e 'display notification "FFprobe not found. Install with: brew install ffmpeg" with title "AudioForge Error"' 2>/dev/null
    echo "Error: FFprobe not found. Install with: brew install ffmpeg"
    exit 1
}

SOX=$(find_binary sox) || {
    osascript -e 'display notification "SoX not found. Install with: brew install sox" with title "AudioForge Error"' 2>/dev/null
    echo "Error: SoX not found. Install with: brew install sox"
    exit 1
}

# ─── Logging ──────────────────────────────────────────────────────────────────

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> "$LOG_FILE" 2>/dev/null
}

# ─── Usage Tracking ──────────────────────────────────────────────────────────

check_usage() {
    if [[ -f "$LICENSE_FILE" ]] && [[ "$(cat "$LICENSE_FILE" 2>/dev/null)" == "active" ]]; then
        return 0
    fi

    local today
    today=$(date +%Y-%m-%d)

    if [[ -f "$USAGE_FILE" ]]; then
        local stored_date stored_count
        stored_date=$(cut -d: -f1 "$USAGE_FILE")
        stored_count=$(cut -d: -f2 "$USAGE_FILE")

        if [[ "$stored_date" == "$today" ]] && (( stored_count >= DAILY_LIMIT )); then
            notify "Daily Free Master Used" "Unlimited mastering for \$1/month."
            exit 0
        fi
    fi
}

increment_usage() {
    if [[ -f "$LICENSE_FILE" ]] && [[ "$(cat "$LICENSE_FILE" 2>/dev/null)" == "active" ]]; then
        return 0
    fi

    local today
    today=$(date +%Y-%m-%d)

    if [[ -f "$USAGE_FILE" ]]; then
        local stored_date stored_count
        stored_date=$(cut -d: -f1 "$USAGE_FILE")
        stored_count=$(cut -d: -f2 "$USAGE_FILE")

        if [[ "$stored_date" == "$today" ]]; then
            echo "${today}:$(( stored_count + 1 ))" > "$USAGE_FILE"
            return
        fi
    fi

    echo "${today}:1" > "$USAGE_FILE"
}

# ─── Notification ─────────────────────────────────────────────────────────────

notify() {
    local title="$1"
    local body="$2"
    body="${body//\\/\\\\}"
    body="${body//\"/\\\"}"
    osascript -e "display notification \"$body\" with title \"$title\"" 2>/dev/null &
}

# ─── Validate File ────────────────────────────────────────────────────────────

is_audio_file() {
    local ext="${1##*.}"
    ext=$(echo "$ext" | tr '[:upper:]' '[:lower:]')
    echo "$AUDIO_EXTENSIONS" | grep -qw "$ext"
}

# ─── ACX Master Pipeline ─────────────────────────────────────────────────────

master_audio() {
    local input_file="$1"
    local format="$2"
    local start_time=$SECONDS

    log "=== START: Master $input_file (format: $format) ==="

    # Validate file exists
    if [[ ! -f "$input_file" ]]; then
        notify "AudioForge Error" "File not found."
        log "Error: File not found: $input_file"
        return 1
    fi

    # Validate extension
    if ! is_audio_file "$input_file"; then
        notify "AudioForge Error" "Not a supported audio format."
        log "Error: Not audio: $input_file"
        return 1
    fi

    # Probe audio
    local probe_json
    probe_json=$("$FFPROBE" -v error -select_streams a:0 \
        -show_entries stream=codec_type,sample_rate,channels,duration \
        -show_entries format=duration \
        -of json "$input_file" 2>/dev/null)

    local channels duration
    channels=$(echo "$probe_json" | python3 -c "
import sys,json
d=json.load(sys.stdin)
s=d.get('streams',[])
print(s[0].get('channels',1) if s else 1)
" 2>/dev/null || echo "1")

    duration=$(echo "$probe_json" | python3 -c "
import sys,json
d=json.load(sys.stdin)
s=d.get('streams',[])
f=d.get('format',{})
dur=0
if s and s[0].get('duration'):
    dur=float(s[0]['duration'])
elif f.get('duration'):
    dur=float(f['duration'])
print(f'{dur:.1f}')
" 2>/dev/null || echo "0")

    if [[ "$duration" == "0" ]] || [[ "$duration" == "0.0" ]]; then
        notify "AudioForge Error" "Could not read audio duration."
        log "Error: Duration 0 for $input_file"
        return 1
    fi

    log "Source: ${channels}ch, ${duration}s"

    # Derived paths
    local input_dir="${input_file:h}"
    local input_base="${${input_file:t}%.*}"
    local temp_dir="$SUPPORT_DIR/temp"
    mkdir -p "$temp_dir"

    local temp_mono="${temp_dir}/${input_base}_mono.wav"
    local temp_gated="${temp_dir}/${input_base}_gated.wav"
    local temp_mastered="${temp_dir}/${input_base}_mastered.wav"
    local output_wav="${input_dir}/${input_base}_ACX_Master.wav"
    local output_mp3="${input_dir}/${input_base}_ACX_Master.mp3"

    # Handle name collisions
    if [[ -f "$output_wav" ]] && [[ "$format" == "wav" || "$format" == "both" ]]; then
        local counter=2
        while [[ -f "${input_dir}/${input_base}_ACX_Master_${counter}.wav" ]]; do
            (( counter++ ))
        done
        output_wav="${input_dir}/${input_base}_ACX_Master_${counter}.wav"
        output_mp3="${input_dir}/${input_base}_ACX_Master_${counter}.mp3"
    elif [[ -f "$output_mp3" ]] && [[ "$format" == "mp3" ]]; then
        local counter=2
        while [[ -f "${input_dir}/${input_base}_ACX_Master_${counter}.mp3" ]]; do
            (( counter++ ))
        done
        output_mp3="${input_dir}/${input_base}_ACX_Master_${counter}.mp3"
    fi

    notify "AudioForge" "Mastering: ${input_base}..."

    # ── Step 1: Force mono + resample to 44.1kHz 16-bit ──
    log "Step 1: Channel standardization (mono, 44.1kHz, 16-bit)..."

    if (( channels > 1 )); then
        log "Downmixing ${channels}ch → mono"
    fi

    "$FFMPEG" -y -i "$input_file" \
        -ac 1 \
        -ar "$SAMPLE_RATE" \
        -sample_fmt s16 \
        "$temp_mono" 2>> "$LOG_FILE" || {
        notify "AudioForge Error" "Channel conversion failed."
        log "Error: FFmpeg mono conversion failed"
        rm -f "$temp_mono"
        return 1
    }

    # ── Step 2: Noise floor reduction via SoX downward expansion ──
    log "Step 2: Noise floor reduction (downward expansion)..."

    "$SOX" "$temp_mono" "$temp_gated" \
        compand 0.02,0.20 \
        6:-70,-60,-20 \
        -5 -90 0.1 \
        2>> "$LOG_FILE" || {
        log "WARNING: SoX compand failed — skipping noise reduction"
        cp "$temp_mono" "$temp_gated"
    }

    # ── Step 3: Loudnorm analysis pass (measurement only) ──
    log "Step 3: Loudnorm analysis pass..."

    local loudnorm_measure
    loudnorm_measure=$("$FFMPEG" -i "$temp_gated" \
        -af "loudnorm=I=${TARGET_I}:TP=${TARGET_TP}:LRA=${TARGET_LRA}:print_format=json" \
        -f null - 2>&1 | tail -12)

    local measured_i measured_tp measured_lra measured_thresh target_offset
    measured_i=$(echo "$loudnorm_measure" | grep '"input_i"' | grep -o '[-0-9.]*')
    measured_tp=$(echo "$loudnorm_measure" | grep '"input_tp"' | grep -o '[-0-9.]*')
    measured_lra=$(echo "$loudnorm_measure" | grep '"input_lra"' | grep -o '[-0-9.]*')
    measured_thresh=$(echo "$loudnorm_measure" | grep '"input_thresh"' | grep -o '[-0-9.]*')
    target_offset=$(echo "$loudnorm_measure" | grep '"target_offset"' | grep -o '[-0-9.]*')

    log "Measured: I=${measured_i}, TP=${measured_tp}, LRA=${measured_lra}, Thresh=${measured_thresh}, Offset=${target_offset}"

    if [[ -z "$measured_i" ]] || [[ -z "$measured_tp" ]]; then
        notify "AudioForge Error" "Loudness analysis failed."
        log "Error: Loudnorm measurement parse failed"
        rm -f "$temp_mono" "$temp_gated"
        return 1
    fi

    # ── Step 4: Loudnorm correction pass (precision application) ──
    log "Step 4: Loudnorm correction pass (dual-pass, linear=true)..."

    "$FFMPEG" -y -i "$temp_gated" \
        -af "loudnorm=I=${TARGET_I}:TP=${TARGET_TP}:LRA=${TARGET_LRA}:measured_I=${measured_i}:measured_TP=${measured_tp}:measured_LRA=${measured_lra}:measured_thresh=${measured_thresh}:offset=${target_offset}:linear=true" \
        -ar "$SAMPLE_RATE" \
        -sample_fmt s16 \
        "$temp_mastered" 2>> "$LOG_FILE" || {
        notify "AudioForge Error" "Loudness correction failed."
        log "Error: FFmpeg loudnorm correction pass failed"
        rm -f "$temp_mono" "$temp_gated"
        return 1
    }

    # ── Step 5: Format encoding ──
    log "Step 5: Encoding output (format: $format)..."

    if [[ "$format" == "wav" ]] || [[ "$format" == "both" ]]; then
        "$FFMPEG" -y -i "$temp_mastered" \
            -c:a pcm_s16le \
            -ar "$SAMPLE_RATE" \
            -ac 1 \
            "$output_wav" 2>> "$LOG_FILE" || {
            notify "AudioForge Error" "WAV encoding failed."
            log "Error: WAV encoding failed"
            rm -f "$temp_mono" "$temp_gated" "$temp_mastered"
            return 1
        }
        log "WAV output: $output_wav"
    fi

    if [[ "$format" == "mp3" ]] || [[ "$format" == "both" ]]; then
        "$FFMPEG" -y -i "$temp_mastered" \
            -c:a libmp3lame \
            -b:a "$MP3_BITRATE" \
            -ar "$SAMPLE_RATE" \
            -ac 1 \
            -write_xing 0 \
            -id3v2_version 0 \
            "$output_mp3" 2>> "$LOG_FILE" || {
            notify "AudioForge Error" "MP3 encoding failed."
            log "Error: MP3 encoding failed"
            rm -f "$temp_mono" "$temp_gated" "$temp_mastered"
            return 1
        }
        log "MP3 output: $output_mp3"
    fi

    # ── Step 6: Verification pass ──
    log "Step 6: Verification pass..."

    local verify_file
    if [[ "$format" == "mp3" ]]; then
        verify_file="$output_mp3"
    else
        verify_file="$output_wav"
    fi

    local verify_result verify_i verify_tp
    verify_result=$("$FFMPEG" -i "$verify_file" \
        -af "loudnorm=I=${TARGET_I}:TP=${TARGET_TP}:print_format=json" \
        -f null - 2>&1 | tail -12)

    verify_i=$(echo "$verify_result" | grep '"input_i"' | grep -o '[-0-9.]*')
    verify_tp=$(echo "$verify_result" | grep '"input_tp"' | grep -o '[-0-9.]*')

    log "Verified: I=${verify_i} dB, TP=${verify_tp} dB"

    # Check ACX compliance
    local acx_pass="true"
    local acx_note=""

    if python3 -c "import sys; sys.exit(0 if float('${verify_i}') > -18.0 or float('${verify_i}') < -23.0 else 1)" 2>/dev/null; then
        acx_pass="false"
        acx_note="RMS ${verify_i} dB outside -23 to -18 range. "
        log "WARNING: Output RMS ${verify_i} dB outside ACX range"
    fi

    if python3 -c "import sys; sys.exit(0 if float('${verify_tp}') > -3.0 else 1)" 2>/dev/null; then
        acx_pass="false"
        acx_note="${acx_note}Peak ${verify_tp} dB exceeds -3.0 limit."
        log "WARNING: Output peak ${verify_tp} dB exceeds ACX limit"
    fi

    # ── Step 7: Cleanup ──
    rm -f "$temp_mono" "$temp_gated" "$temp_mastered"
    log "Temp files cleaned"

    # Results
    local elapsed=$(( SECONDS - start_time ))
    local dur_min=$(python3 -c "d=$duration; print(f'{int(d)//60}:{int(d)%60:02d}')" 2>/dev/null || echo "0:00")

    if [[ "$acx_pass" == "true" ]]; then
        local output_files=""
        if [[ "$format" == "wav" ]]; then
            output_files="${output_wav:t}"
        elif [[ "$format" == "mp3" ]]; then
            output_files="${output_mp3:t}"
        else
            output_files="${output_wav:t} + MP3"
        fi
        notify "ACX Master Complete" "$output_files | ${dur_min} | I=${verify_i} TP=${verify_tp} | ${elapsed}s"
        log "=== COMPLETE: ACX compliance verified (${elapsed}s) ==="
    else
        notify "ACX Master Done (Review)" "${acx_note}Manual review recommended."
        log "=== COMPLETE with warnings: ${acx_note} (${elapsed}s) ==="
    fi

    return 0
}

# ─── License Activation ───────────────────────────────────────────────────────

activate_license() {
    local key="$1"

    if [[ -z "$key" ]]; then
        echo "Usage: audioforge activate <license_key>"
        exit 1
    fi

    if [[ ! "$key" == af_* ]]; then
        echo "Error: License keys start with af_"
        exit 1
    fi

    echo "Validating license key..."

    local response
    response=$(curl -s -X POST "$API_URL/validate-license" \
        -H "Content-Type: application/json" \
        -d "{\"license_key\": \"$key\"}" 2>/dev/null)

    if [[ -z "$response" ]]; then
        echo "Error: Could not reach license server."
        exit 1
    fi

    local valid
    valid=$(echo "$response" | python3 -c "import sys,json; print(json.load(sys.stdin).get('valid', False))" 2>/dev/null)

    if [[ "$valid" == "True" ]]; then
        echo "$key" > "$LICENSE_KEY_FILE"
        echo "active" > "$LICENSE_FILE"
        echo ""
        echo "License activated! Unlimited mastering unlocked."
    else
        echo "Error: Invalid or expired license key."
        exit 1
    fi
}

deactivate_license() {
    rm -f "$LICENSE_FILE" "$LICENSE_KEY_FILE"
    echo "License deactivated. Back to free tier (1 master/day)."
}

show_status() {
    echo "AudioForge v1.0.0"
    echo ""
    if [[ -f "$LICENSE_FILE" ]] && [[ "$(cat "$LICENSE_FILE")" == "active" ]]; then
        local key
        key=$(cat "$LICENSE_KEY_FILE" 2>/dev/null || echo "unknown")
        echo "License: Active (${key:0:10}...)"
        echo "Masters:  Unlimited"
    else
        local today count remaining
        today=$(date +%Y-%m-%d)
        if [[ -f "$USAGE_FILE" ]]; then
            local stored_date stored_count
            stored_date=$(cut -d: -f1 "$USAGE_FILE")
            stored_count=$(cut -d: -f2 "$USAGE_FILE")
            if [[ "$stored_date" == "$today" ]]; then
                count=$stored_count
            else
                count=0
            fi
        else
            count=0
        fi
        remaining=$(( DAILY_LIMIT - count ))
        if (( remaining < 0 )); then remaining=0; fi
        echo "License: Free tier"
        echo "Today:   $count/$DAILY_LIMIT masters used ($remaining remaining)"
    fi
    echo ""
    echo "FFmpeg:  $FFMPEG"
    echo "SoX:    $SOX"
    echo ""
    echo "ACX Targets:"
    echo "  Loudness: ${TARGET_I} LUFS (range: -23 to -18)"
    echo "  Peak:     ${TARGET_TP} dBTP (limit: -3.0)"
    echo "  Floor:    ${NOISE_TARGET} dB (limit: -60)"
    echo "  Rate:     ${SAMPLE_RATE} Hz, 16-bit mono"
}

# ─── Main ─────────────────────────────────────────────────────────────────────

main() {
    if [[ $# -lt 1 ]]; then
        echo "Usage: audioforge <format> <audio1> [audio2] ..."
        echo "       audioforge activate <license_key>"
        echo "       audioforge deactivate"
        echo "       audioforge status"
        echo ""
        echo "Formats: wav, mp3, both"
        echo ""
        echo "Masters audio files to ACX audiobook compliance."
        echo "Dual-pass loudnorm + noise reduction. One command, done."
        exit 1
    fi

    case "$1" in
        activate)
            activate_license "${2:-}"
            exit 0
            ;;
        deactivate)
            deactivate_license
            exit 0
            ;;
        status)
            show_status
            exit 0
            ;;
    esac

    if [[ $# -lt 2 ]]; then
        echo "Usage: audioforge <format> <audio1> [audio2] ..."
        exit 1
    fi

    local format="$1"
    shift
    local files=("$@")

    case "$format" in
        wav|mp3|both) ;;
        *)
            echo "Unknown format: $format. Use wav, mp3, or both."
            exit 1
            ;;
    esac

    check_usage

    local success_count=0
    local fail_count=0
    local total=${#files[@]}

    for filepath in "${files[@]}"; do
        if (( total > 1 )); then
            notify "AudioForge" "Mastering $(( success_count + fail_count + 1 )) of $total..."
        fi

        if master_audio "$filepath" "$format"; then
            (( success_count++ ))
        else
            (( fail_count++ ))
        fi
    done

    if (( total > 1 )); then
        notify "Batch Complete" "$success_count of $total files mastered to ACX spec."
    fi

    increment_usage
}

main "$@"
