<p align="center">
  <img src="Resources/AppIcon-Source.png" width="128" height="128" alt="FreeFlow icon">
</p>

<h1 align="center">FreeFlow for OpenAI</h1>

This fork of [FreeFlow](https://github.com/zachlatta/freeflow) uses one OpenAI API key for dictation and optional text processing. It runs on macOS 13 or later. OpenAI API usage is billed separately.

## Quick Start

1. On a Mac with Xcode command line tools, build this fork with `make CODESIGN_IDENTITY=-` and open `build/FreeFlow Dev.app`. For repeated builds see [signing instructions](CONTRIBUTING.md). The upstream DMG contains the original app.
2. Enter an [OpenAI API key](https://platform.openai.com/api-keys). Allow Microphone and Accessibility for recording and pasting.
3. Hold `Fn` to talk, or tap `Command-Fn` to start and stop dictation. The app uploads the recording when you stop.
4. Choose **Preserve exact wording** and leave **Output Language** unset for transcription alone. Edit Mode and voice macros remain separate options.

## Features

- **Custom shortcuts:** Customize both hold-to-talk and toggle dictation shortcuts. If your toggle shortcut extends your hold shortcut, you can start in hold mode and press the extra modifier keys to latch into tap mode without stopping the recording. You can also turn on double-tapping the hold shortcut to lock recording, then press it again to stop. Each shortcut can inherit the global Preserve exact wording setting or override it with exact wording or cleanup. The choice is fixed when recording starts; Output Language and Edit Mode retain their existing behavior.
- **Original-field insertion (opt in):** Enable **Insert into the original field** in Settings → General → Text insertion to keep dictation tied to its starting field when switching windows. This is off by default and applies to new dictations; otherwise dictation pastes into the currently focused field. Changed or unavailable fields and unconfirmed writes leave the transcript available through Paste Again rather than risking a misplaced or duplicate paste. Paste fallback, or Enter when an editor loses background focus, may briefly activate the original app before restoring your previous focus.
- **Custom vocabulary:** Add names, jargon, and project-specific words that FreeFlow should preserve during cleanup.

## Edit Mode

Edit Mode lets you highlight existing text and transform it with a spoken instruction, like "make this shorter" or "turn this into bullets." Enable it in settings, then use your normal dictation shortcut on selected text, or choose Manual mode to require an extra modifier key.

## Privacy

The app connects only to `api.openai.com`. It validates the key via `/v1/models` and sends audio to `/v1/audio/transcriptions` using `gpt-transcribe`. Cleanup, translation and Edit Mode use Chat Completions with `gpt-5.4-mini` and `gpt-5.4-nano` as a fallback. These requests include the transcript, applicable prompt and vocabulary, and the selected text for Edit Mode. The app collects no screenshots or window context and sends no analytics. It does not check for updates.

The macOS Keychain stores the API key. On upgrade, the app only activates a key already shared by transcription and cleanup at the official OpenAI endpoint. Other file-based keys move to inactive Keychain items for recovery. For a split setup, enter an OpenAI key again to use it for both operations. Migration verifies each write before removing old file credentials. If migration fails, the original file can still contain keys. Check Keychain access and reopen the app.

Run Log keeps up to 20 runs locally, including audio, transcripts, prompts and text used for Edit Mode. Clear the log to delete these entries. Opening an older history removes captured context, screenshots and associated assembled prompts. Existing manual exports are unaffected.

## Custom Cleanup

You can customize the cleanup instructions under **Settings → Prompts**.

<details>
  <summary>Simple post-processing prompt</summary>

  <pre><code>You are a dictation post-processor. You receive raw speech-to-text output and return clean text ready to be typed into an application.

Your job:
- Remove filler words (um, uh, you know, like) unless they carry meaning.
- Fix spelling, grammar, and punctuation errors.
- When the transcript already contains a word that is a close misspelling of a name or term from custom vocabulary, correct the spelling. Never insert names or terms that the speaker did not say.
- Preserve the speaker's intent, tone, and meaning exactly.

Output rules:
- Return ONLY the cleaned transcript text, nothing else. So NEVER output words like "Here is the cleaned transcript text:"
- If the transcription is empty, return exactly: EMPTY
- Do not add words, names, or content that are not in the transcription.
- Do not change the meaning of what was said.

Example:
RAW_TRANSCRIPTION: "hey um so i just wanted to like follow up on the meating from yesterday i think we should definately move the dedline to next friday becuz the desine team still needs more time to finish the mock ups and um yeah let me know if that works for you ok thanks"

Then your response would be ONLY the cleaned up text, so here your response is ONLY:
"Hey, I just wanted to follow up on the meeting from yesterday. I think we should definitely move the deadline to next Friday because the design team still needs more time to finish the mockups. Let me know if that works for you. Thanks."</code></pre>
</details>

## Timeouts

The default timeout is 20 seconds. Use macOS defaults to change it for the development build.

```bash
defaults write com.zachlatta.freeflow.dev transcription_timeout_seconds -float 120
defaults write com.zachlatta.freeflow.dev post_processing_timeout_seconds -float 120
```

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for how to set up the project, build, test, and submit changes.

## License

Licensed under the MIT license.
