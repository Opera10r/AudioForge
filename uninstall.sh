#!/bin/bash
# AudioForge Uninstaller

set -euo pipefail

echo ""
echo "========================================="
echo "       AudioForge Uninstaller"
echo "========================================="
echo ""

echo "-> Removing engine..."
rm -rf "$HOME/.local/share/AudioForge"

echo "-> Removing CLI symlink..."
rm -f "$HOME/.local/bin/audioforge"

echo "-> Removing Quick Actions..."
rm -rf "$HOME/Library/Services/AudioForge — Master to WAV.workflow"
rm -rf "$HOME/Library/Services/AudioForge — Master to MP3.workflow"
rm -rf "$HOME/Library/Services/AudioForge — Master to Both.workflow"

echo "-> Removing app support data..."
rm -rf "$HOME/Library/Application Support/AudioForge"

echo "-> Refreshing Finder..."
/System/Library/CoreServices/pbs -flush 2>/dev/null || true
killall Finder 2>/dev/null || true

echo ""
echo "  AudioForge has been uninstalled."
echo "  FFmpeg and SoX were NOT removed."
echo ""
