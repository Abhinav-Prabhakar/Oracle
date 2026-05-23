#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$SCRIPT_DIR"
SUPERTONIC_DIR="$PROJECT_DIR/../supertonic"

echo "=================================="
echo "  Oracle Setup"
echo "=================================="
echo ""

# Check dependencies
if ! command -v git &> /dev/null; then
    echo "Error: git is required but not installed."
    exit 1
fi

if ! command -v swift &> /dev/null; then
    echo "Error: Swift is required. Please install Xcode."
    exit 1
fi

if ! command -v xcodegen &> /dev/null; then
    echo "Installing xcodegen..."
    brew install xcodegen 2>/dev/null || {
        echo "Error: Failed to install xcodegen. Please install it manually:"
        echo "  brew install xcodegen"
        exit 1
    }
fi

# Install git-lfs
if ! command -v git-lfs &> /dev/null; then
    echo "Installing git-lfs..."
    brew install git-lfs 2>/dev/null || true
fi
git lfs install 2>/dev/null || true

# Generate Xcode project
echo ""
echo "Generating Xcode project..."
cd "$PROJECT_DIR"
xcodegen generate

echo ""
echo "=================================="
echo "  Setup Complete!"
echo "=================================="
echo ""
echo "IMPORTANT: To avoid permission prompts EVERY time you run the app,"
echo "you MUST code-sign it with a consistent identity."
echo ""
echo "Option A (Recommended): Open Oracle.xcodeproj in Xcode,"
echo "  go to Signing & Capabilities, and select your Development Team."
echo ""
echo "Option B (No Apple ID): Run ./sign-local.sh after building."
echo "  This creates a self-signed certificate and signs the app with it."
echo ""
echo "Next steps:"
echo "1. Open Oracle.xcodeproj in Xcode"
echo "2. Select your team for code signing (or run ./sign-local.sh later)"
echo "3. Build and run (Cmd+R)"
echo "4. Add your LLM API keys in Oracle Settings"
echo "5. Configure your self-hosted openai-edge-tts API in Settings"
echo "6. Press Cmd+Shift+Space to activate Oracle"
echo ""
