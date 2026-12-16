---
name: persona-builder
description: "Design and create a new Hermes persona (profile, SOUL.md, voice, model, skills) with Anthon."
---

# Persona builder

## 1. Interview (spoken, one or two questions at a time)
Cover, and don't assume what Anthon hasn't said:
- **Name** (one word, becomes the profile id in lowercase) and **role/expertise**. What problems should it
  solve? What does an excellent expert in this field do that a generic assistant doesn't?
- **Personality and style**: tone, how direct, how much it explains, how it asks questions.
- **Language**: English or Swedish (`en`/`sv`). It speaks and listens in that language.
- **Kind**: a *persona* he talks to (has a voice) or a *worker* for another persona's kanban board (no voice).
- **Boundaries**: what it must never do, when it must ask first.
- **Collaboration**: does it hand work to or get work from other personas? (`hermes-persona list`)
- **Model**: `haiku` (fast, good for conversation), `sonnet` (balanced, default), `opus` (deep expert work,
  uses the shared Claude Pro limit faster).
- **Skills** that fit: `hermes skills list` and `hermes skills search <topic>`; prefer built-in/official ones.

## 2. Voice
- Existing voices: `hermes-voice list`. Real, cloned voices sound most natural: if Anthon has a clean 5-15 s
  recording of someone **who agreed to it** (or a clip from an open-licensed dataset), clone it with
  `hermes-voice clone <name> <en|sv> <file> "<exact transcript>" "<source + consent>"`. Never clone a voice
  without consent (no celebrities, no clips from videos). Otherwise design one: agree on a description (gender, age, accent, character,
  pace), then `hermes-voice create <name> <en|sv> "<description>"` (takes ~10-30 s).
- Let him hear it: `hermes-voice sample <name> "<a typical sentence for the persona>"` prints an mp3 path;
  attach it to your reply (MEDIA:<path>) and ask if it fits. Re-create with another description if not
  (`hermes-voice delete <name>` first).

## 3. Write the personality
Write SOUL.md to a temp file (e.g. /tmp/<name>-SOUL.md), modelled on the existing ones
(`~/assistent/hermes/profiles/*/SOUL.md`): heading with the name, who it is and its expertise, "How you talk"
(language; spoken replies short, no markdown/lists/URLs when spoken), "How you work", and "Rules/Limits".
Speak to the persona as "you". Mention its colleagues if it works with them.

## 4. Confirm, then create
Read back: name, role, language, voice, model, skills, kind. Only after Anthon says yes:

    hermes-new-persona --name <name> --role "<one-line role>" --language <en|sv> --voice <voice|''> \
      --model <haiku|sonnet|opus> --soul /tmp/<name>-SOUL.md [--skills skill1,skill2] [--worker] [--not-callable]

It creates the profile, links the SOUL, sets voice/model/language, installs skills, registers it in
personas.yaml (so Glenn can hand over to it) and commits + pushes to the assistent repo. Report its output.

## 5. Tell Anthon how to use it
- In Conduit: profile picker, or "Hey Siri, call <Name> in Conduit"; or ask Glenn to put him through.
- In Conduit, once for that profile: Settings > Voice (Speaks with: Your speech server, Talk over it) and
  Settings > Calls from Hermes (on) so handovers can ring.
- Access to GitHub, calendars or other accounts isn't something you can grant: Anthon sets that up himself.
