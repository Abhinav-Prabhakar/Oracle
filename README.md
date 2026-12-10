<p align="center">
  <img src="Resources/banner.png" alt="Oracle — what Siri should've been" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-15%2B-101216?style=flat-square&logo=apple&logoColor=white" alt="macOS 15+">
  <img src="https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/License-MIT-2DD4BF?style=flat-square" alt="MIT License">
  <img src="https://img.shields.io/github/stars/Abhinav-Prabhakar/Oracle?style=flat-square" alt="GitHub stars">
  <img src="https://img.shields.io/github/last-commit/Abhinav-Prabhakar/Oracle?style=flat-square" alt="Last commit">
  <img src="https://img.shields.io/github/repo-size/Abhinav-Prabhakar/Oracle?style=flat-square" alt="Repository size">
  <img src="https://img.shields.io/badge/OpenAI--compatible-F59E0B?style=flat-square" alt="OpenAI-compatible providers">
  <img src="https://img.shields.io/badge/13%20tools-EA580C?style=flat-square" alt="13 built-in tools">
</p>

<p align="center"><b>Menu-bar voice assistant for macOS. Press ⌘⇧Space, talk — it transcribes, thinks, runs tools, speaks back.</b></p>

<p align="center">
  <img src="assets/readme/oracle-orb.gif" alt="Oracle orb cycling through idle, listening, thinking and speaking states" width="420">
</p>

<p align="center">
  <img src="assets/readme/feature-strip.png" alt="13 tools grouped as Reach, Mac, and Files and Shell" width="100%">
</p>

<p align="center">⚡ Streaming answers · 🌡️ temperature + custom system prompt · 🎧 API or on-device transcription · 🗂️ conversation history · 🎨 orb themes: Ember · Teal · Slate</p>

## See it

<p align="center">
  <img src="assets/readme/shot-hero.png" alt="Oracle panel open on the Mac desktop, mid-conversation" width="100%">
</p>

<table>
  <tr>
    <td width="50%"><img src="assets/readme/shot-mobile.png" alt="Oracle panel close-up" width="100%"></td>
    <td width="50%" align="center"><img src="assets/readme/app-icon-1024.png" alt="Oracle app icon" width="45%"></td>
  </tr>
</table>

## Under the hood

<p align="center">
  <img src="assets/readme/architecture.png" alt="Pipeline diagram: hotkey, listen, transcribe, think, tools, speak — multi-turn loop" width="100%">
</p>

```
Sources/Oracle/
├── Models/                 providers · conversations · tools
├── Services/               record · transcribe · LLM · TTS · execute
├── UI/                     orb · panel · settings · setup checklist · tokens
├── Utils/                  keychain · networking
├── AppState.swift          @Observable pipeline coordinator
└── OracleApp.swift         menu-bar entry point
```

## Get Oracle

```bash
git clone https://github.com/Abhinav-Prabhakar/Oracle.git Oracle
cd Oracle
./setup.sh            # dependencies + Xcode project
open Oracle.xcodeproj # select your team, then ⌘R
./sign-local.sh       # local signing helper
```

- 🧭 **Settings → Setup checklist** — tick each step
- 🔌 **Intelligence** — preset (OpenAI · OpenRouter · Groq · Together · DeepSeek · Ollama · LM Studio), key + model
- 🎙️ **Voice** — pick an edge voice, preview it
- ⌨️ **⌘⇧Space** — talk, or just type

## Shortcuts

| ⌨️ | Action |
| --- | --- |
| `⌘⇧Space` | Talk |
| Type + `↩` | Send |
| `esc` | Dismiss |
| `⌘,` | Settings |
| Click the orb | Stop |

## Safe by default

- 🔑 API keys live in the macOS Keychain
- ✋ Shell commands + file writes wait for your confirmation
- 🎙️ TTS runs on your own server (default `localhost:5050`)
- 📦 Sandboxed app, hardened runtime
- 🚨 Errors surface in the UI — never a silent fallback

## What's next

- [ ] On-device STT (WhisperKit)
- [ ] Wake word
- [ ] Calendar + reminders tools
- [ ] Vision / screen understanding
- [ ] Plugin tools

<p align="center">
  <a href="https://github.com/travisvn/openai-edge-tts">openai-edge-tts</a> powers the self-hosted voices ·
  <a href="https://github.com/sindresorhus/KeyboardShortcuts">KeyboardShortcuts</a> by Sindre Sorhus<br>
  MIT License
</p>
