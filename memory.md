# Oracle — Session Memory

Native macOS 15+ menu-bar voice assistant (Swift 6, SwiftUI, LSUIElement).
Press `Cmd+Shift+Space`, talk or type; it transcribes, streams an LLM reply,
runs tools, and speaks back. Repo: https://github.com/Abhinav-Prabhakar/Oracle

## Architecture

- `AppState` (@Observable @MainActor) coordinates the pipeline:
  listen -> transcribe -> stream LLM -> execute tools -> speak -> listen again.
- `Models/`: Provider, AIModel, AppSettings (persisted prefs incl. OrbTheme,
  temperature, custom system prompt, speak/auto-listen toggles),
  ConversationMessage/ChatSession (Codable, timestamps), ToolDefinition (13 tools).
- `Services/`: AudioRecorder, AudioPlayerService, SpeechRecognitionService
  (API `/audio/transcriptions` or on-device macOS), LLMService (streaming,
  OpenAI-compatible, `testConnection`, `fetchModelIDs`), ToolExecutor,
  ExternalTTSService (self-hosted openai-edge-tts, default
  `http://localhost:5050/v1`, voice preview), HotkeyManager.
- `UI/`: AssistantPanel (shape-shifting pill/card inside fixed 600x700 panel,
  glass dock with text input, pictorial suggestion tiles, history popover),
  OrbView (theme palettes ember/teal/slate, equalizer ring, orbiting sparks,
  Reduce Motion static fallback), ConversationView (hover-revealed copy/speak),
  ToolCallView (one-line pills, 13 glyphs, wordless status badges),
  ToolConfirmationView (dock drawer, focus defaults to Cancel),
  SettingsView (icon-rail sections: Setup/Voice/Intelligence/Listening/
  Behaviour/Shortcuts/About, provider presets + connection tests, analog gauges),
  SetupChecklistView (readiness ring, permission deep links), DesignTokens.

## Tools (13)

web_search, fetch_url, get_weather, get_datetime (Reach) ·
open_application, run_applescript, get_clipboard, set_clipboard, system_info (Mac) ·
list_directory, read_file, write_file, execute_shell (Files & Shell).
`write_file` and destructive shell commands require user confirmation.
Multi-tool calls queue; the LLM continues once when the queue drains.

## Persistence & privacy

- API keys in macOS Keychain only. Providers/models/prefs in UserDefaults.
- Conversations auto-save as sessions (max 30) on dismiss/new/load;
  reopen or delete from the panel history popover.
- Every error surfaces in the UI banner/chip. No silent fallbacks.

## Build

```bash
./setup.sh            # xcodegen + deps
xcodegen generate
xcodebuild -project Oracle.xcodeproj -scheme Oracle -configuration Debug \
  CODE_SIGNING_ALLOWED=NO build
```

Signing: select a team in Xcode, or `./sign-local.sh` after building
(consistent identity avoids repeated permission prompts).
App icon: `Resources/Oracle.icns` (copied by a post-build script in
project.yml — XcodeGen filters .icns from resources; asset catalog kept too).

## Public face

- `docs/` — static landing page (served by GitHub Pages from main/docs).
- `assets/readme/` — banner, orb GIF, feature strip, architecture diagram,
  screenshots; generator: `assets/readme/generate_assets.py`.

## Known gaps / next

- End-to-end voice pipeline needs a signed build + real provider/TTS server to test.
- Roadmap: on-device STT (WhisperKit), wake word, calendar/reminders tools,
  vision/screen understanding, plugin tools.
