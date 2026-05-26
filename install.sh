#!/bin/bash
# AudioForge Installer
# Installs the ACX mastering engine and Finder Quick Actions

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
INSTALL_DIR="$HOME/.local/share/AudioForge"
SERVICES_DIR="$HOME/Library/Services"
SUPPORT_DIR="$HOME/Library/Application Support/AudioForge"

echo ""
echo "========================================="
echo "        AudioForge Installer"
echo "  Right-click audio. ACX mastered."
echo "========================================="
echo ""

# ─── Check FFmpeg ─────────────────────────────────────────────────────────────

echo "-> Checking for FFmpeg..."
if command -v ffmpeg &>/dev/null; then
    echo "   Found: $(which ffmpeg)"
else
    echo ""
    echo "   FFmpeg not found!"
    echo "   AudioForge needs FFmpeg for loudness processing."
    echo ""
    echo "   Install it with:"
    echo "     brew install ffmpeg"
    echo ""
    echo "   Then re-run this installer."
    exit 1
fi

# ─── Check SoX ────────────────────────────────────────────────────────────────

echo "-> Checking for SoX..."
if command -v sox &>/dev/null; then
    echo "   Found: $(which sox)"
else
    echo ""
    echo "   SoX not found!"
    echo "   AudioForge needs SoX for noise floor reduction."
    echo ""
    echo "   Install it with:"
    echo "     brew install sox"
    echo ""
    echo "   Then re-run this installer."
    exit 1
fi

# ─── Install core script ─────────────────────────────────────────────────────

echo "-> Installing mastering engine..."
mkdir -p "$INSTALL_DIR"
cp "$SCRIPT_DIR/src/audioforge.sh" "$INSTALL_DIR/audioforge.sh"
chmod +x "$INSTALL_DIR/audioforge.sh"

# ─── CLI symlink ──────────────────────────────────────────────────────────────

echo "-> Installing 'audioforge' command..."
mkdir -p "$HOME/.local/bin"
ln -sf "$INSTALL_DIR/audioforge.sh" "$HOME/.local/bin/audioforge"

if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    echo ""
    echo "   NOTE: Add ~/.local/bin to your PATH by adding this to your ~/.zshrc:"
    echo "     export PATH=\"\$HOME/.local/bin:\$PATH\""
    echo ""
fi

# ─── Create support directory ─────────────────────────────────────────────────

mkdir -p "$SUPPORT_DIR"

# ─── Generate Quick Action workflows ─────────────────────────────────────────

create_workflow() {
    local name="$1"
    local format="$2"
    local workflow_dir="$SERVICES_DIR/AudioForge — ${name}.workflow"

    rm -rf "$workflow_dir"
    mkdir -p "$workflow_dir/Contents/QuickLook"

    if [[ -f "$SCRIPT_DIR/src/Thumbnail.png" ]]; then
        cp "$SCRIPT_DIR/src/Thumbnail.png" "$workflow_dir/Contents/QuickLook/Thumbnail.png"
    fi

    local uuid1 uuid2 uuid3
    uuid1=$(uuidgen)
    uuid2=$(uuidgen)
    uuid3=$(uuidgen)

    cat > "$workflow_dir/Contents/Info.plist" << INFOPLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>NSServices</key>
	<array>
		<dict>
			<key>NSBackgroundColorName</key>
			<string>background</string>
			<key>NSIconName</key>
			<string>NSActionTemplate</string>
			<key>NSMenuItem</key>
			<dict>
				<key>default</key>
				<string>AudioForge — ${name}</string>
			</dict>
			<key>NSMessage</key>
			<string>runWorkflowAsService</string>
			<key>NSRequiredContext</key>
			<dict>
				<key>NSApplicationIdentifier</key>
				<string>com.apple.finder</string>
			</dict>
			<key>NSSendFileTypes</key>
			<array>
				<string>public.audio</string>
				<string>public.item</string>
			</array>
		</dict>
	</array>
</dict>
</plist>
INFOPLIST

    cat > "$workflow_dir/Contents/document.wflow" << WFLOW
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>AMApplicationBuild</key>
	<string>534</string>
	<key>AMApplicationVersion</key>
	<string>2.10</string>
	<key>AMDocumentVersion</key>
	<string>2</string>
	<key>actions</key>
	<array>
		<dict>
			<key>action</key>
			<dict>
				<key>AMAccepts</key>
				<dict>
					<key>Container</key>
					<string>List</string>
					<key>Optional</key>
					<true/>
					<key>Types</key>
					<array>
						<string>com.apple.cocoa.string</string>
					</array>
				</dict>
				<key>AMActionVersion</key>
				<string>2.0.3</string>
				<key>AMApplication</key>
				<array>
					<string>Automator</string>
				</array>
				<key>AMParameterProperties</key>
				<dict>
					<key>COMMAND_STRING</key>
					<dict/>
					<key>CheckedForUserDefaultShell</key>
					<dict/>
					<key>inputMethod</key>
					<dict/>
					<key>shell</key>
					<dict/>
					<key>source</key>
					<dict/>
				</dict>
				<key>AMProvides</key>
				<dict>
					<key>Container</key>
					<string>List</string>
					<key>Types</key>
					<array>
						<string>com.apple.cocoa.string</string>
					</array>
				</dict>
				<key>ActionBundlePath</key>
				<string>/System/Library/Automator/Run Shell Script.action</string>
				<key>ActionName</key>
				<string>Run Shell Script</string>
				<key>ActionParameters</key>
				<dict>
					<key>COMMAND_STRING</key>
					<string>"$INSTALL_DIR/audioforge.sh" "$format" "\$@"</string>
					<key>CheckedForUserDefaultShell</key>
					<true/>
					<key>inputMethod</key>
					<integer>1</integer>
					<key>shell</key>
					<string>/bin/zsh</string>
					<key>source</key>
					<string></string>
				</dict>
				<key>BundleIdentifier</key>
				<string>com.apple.RunShellScript</string>
				<key>CFBundleVersion</key>
				<string>2.0.3</string>
				<key>CanShowSelectedItemsWhenRun</key>
				<false/>
				<key>CanShowWhenRun</key>
				<true/>
				<key>Category</key>
				<array>
					<string>AMCategoryUtilities</string>
				</array>
				<key>Class Name</key>
				<string>RunShellScriptAction</string>
				<key>InputUUID</key>
				<string>${uuid1}</string>
				<key>Keywords</key>
				<array>
					<string>Shell</string>
					<string>Script</string>
					<string>Command</string>
					<string>Run</string>
					<string>Unix</string>
				</array>
				<key>OutputUUID</key>
				<string>${uuid2}</string>
				<key>UUID</key>
				<string>${uuid3}</string>
				<key>UnlocalizedApplications</key>
				<array>
					<string>Automator</string>
				</array>
				<key>arguments</key>
				<dict>
					<key>0</key>
					<dict>
						<key>default value</key>
						<integer>0</integer>
						<key>name</key>
						<string>inputMethod</string>
						<key>required</key>
						<string>0</string>
						<key>type</key>
						<string>0</string>
						<key>uuid</key>
						<string>0</string>
					</dict>
					<key>1</key>
					<dict>
						<key>default value</key>
						<false/>
						<key>name</key>
						<string>CheckedForUserDefaultShell</string>
						<key>required</key>
						<string>0</string>
						<key>type</key>
						<string>0</string>
						<key>uuid</key>
						<string>1</string>
					</dict>
					<key>2</key>
					<dict>
						<key>default value</key>
						<string></string>
						<key>name</key>
						<string>source</string>
						<key>required</key>
						<string>0</string>
						<key>type</key>
						<string>0</string>
						<key>uuid</key>
						<string>2</string>
					</dict>
					<key>3</key>
					<dict>
						<key>default value</key>
						<string></string>
						<key>name</key>
						<string>COMMAND_STRING</string>
						<key>required</key>
						<string>0</string>
						<key>type</key>
						<string>0</string>
						<key>uuid</key>
						<string>3</string>
					</dict>
					<key>4</key>
					<dict>
						<key>default value</key>
						<string>/bin/sh</string>
						<key>name</key>
						<string>shell</string>
						<key>required</key>
						<string>0</string>
						<key>type</key>
						<string>0</string>
						<key>uuid</key>
						<string>4</string>
					</dict>
				</dict>
				<key>conversionLabel</key>
				<integer>0</integer>
				<key>isViewVisible</key>
				<integer>1</integer>
				<key>location</key>
				<string>309.000000:305.000000</string>
				<key>nibPath</key>
				<string>/System/Library/Automator/Run Shell Script.action/Contents/Resources/Base.lproj/main.nib</string>
			</dict>
			<key>isViewVisible</key>
			<integer>1</integer>
		</dict>
	</array>
	<key>connectors</key>
	<dict/>
	<key>workflowMetaData</key>
	<dict>
		<key>applicationBundleID</key>
		<string>com.apple.finder</string>
		<key>applicationBundleIDsByPath</key>
		<dict>
			<key>/System/Library/CoreServices/Finder.app</key>
			<string>com.apple.finder</string>
		</dict>
		<key>applicationPath</key>
		<string>/System/Library/CoreServices/Finder.app</string>
		<key>applicationPaths</key>
		<array>
			<string>/System/Library/CoreServices/Finder.app</string>
		</array>
		<key>inputTypeIdentifier</key>
		<string>com.apple.Automator.fileSystemObject</string>
		<key>outputTypeIdentifier</key>
		<string>com.apple.Automator.nothing</string>
		<key>presentationMode</key>
		<integer>15</integer>
		<key>processesInput</key>
		<false/>
		<key>serviceApplicationBundleID</key>
		<string>com.apple.finder</string>
		<key>serviceApplicationPath</key>
		<string>/System/Library/CoreServices/Finder.app</string>
		<key>serviceInputTypeIdentifier</key>
		<string>com.apple.Automator.fileSystemObject</string>
		<key>serviceOutputTypeIdentifier</key>
		<string>com.apple.Automator.nothing</string>
		<key>serviceProcessesInput</key>
		<false/>
		<key>systemImageName</key>
		<string>NSActionTemplate</string>
		<key>useAutomaticInputType</key>
		<false/>
		<key>workflowTypeIdentifier</key>
		<string>com.apple.Automator.servicesMenu</string>
	</dict>
</dict>
</plist>
WFLOW

    echo "   AudioForge — ${name}"
}

echo ""
echo "-> Installing Quick Actions..."

create_workflow "Master to WAV"    "wav"
create_workflow "Master to MP3"    "mp3"
create_workflow "Master to Both"   "both"

# ─── Refresh & Enable ────────────────────────────────────────────────────────

echo ""
echo "-> Refreshing Finder services..."
/System/Library/CoreServices/pbs -flush 2>/dev/null || true
killall Finder 2>/dev/null || true

echo ""
echo "========================================="
echo "        Almost there!"
echo "========================================="
echo ""
echo "  macOS requires you to enable the"
echo "  Quick Actions manually."
echo ""
echo "  Opening System Settings now..."
echo ""
echo "  1. Click 'Finder Extensions'"
echo "  2. Toggle ON all AudioForge items"
echo "  3. Close System Settings"
echo ""

open "x-apple.systempreferences:com.apple.ExtensionsPreferences" 2>/dev/null || \
    open "x-apple.systempreferences:com.apple.preference.extensions" 2>/dev/null || true

read -p "Press Enter after enabling the extensions... "

echo ""
echo "========================================="
echo "      Installation Complete!"
echo "========================================="
echo ""
echo "  Right-click any audio file in Finder"
echo "  -> Quick Actions -> AudioForge"
echo ""
echo "  Actions:"
echo "    Master to WAV  — 16-bit PCM for ACX upload"
echo "    Master to MP3  — 192kbps CBR for review"
echo "    Master to Both — WAV + MP3 in one click"
echo ""
echo "  What it does:"
echo "    - Forces mono, 44.1kHz, 16-bit"
echo "    - Reduces noise floor below -60 dB"
echo "    - Dual-pass loudnorm to -20 LUFS"
echo "    - Caps true peak at -3.1 dBTP"
echo "    - Verifies ACX compliance"
echo ""
echo "  Free: 1 master/day"
echo "  Unlimited: \$1/month"
echo ""
echo "  CLI commands:"
echo "    audioforge status"
echo "    audioforge activate <key>"
echo ""
echo "  Requirements:"
echo "    brew install ffmpeg sox"
echo ""
