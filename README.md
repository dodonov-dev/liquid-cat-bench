# Liquid Cat Bench

https://andreydodonov-eh.github.io/liquid-cat-bench/

Prompt, verbatim:

```
Can you make me an animation of a cartoonish cat being "liquid"? I.e. going into a narrow
    tube like liquid and coming out
          ; not with current renderer; just an svg or something similar Format should be
    progably html so that you can use js etc. to deliver best results
```

- One attempt per model, reasoning effort high, no output cap (gemini-3.1-pro-high = proxy id gemini-3.1-pro-low run at high effort).
- Via CLIProxyAPI (`/v1/chat/completions`, no tools); Muse Spark, Kimi, GLM via Cursor `agent --mode ask`; claude-haiku-5-5 and claude-fable-5-2 (not in the proxy's catalog) via `claude -p`, tools off, system prompt cut to Claude Code's identity line.
- Claude requests carry the proxy's Claude Code system prompt; Cursor adds its own agent prompt.
- `(… agent)` entries: the model in its own CLI (`native.sh`: Codex, Cursor, agy; grok-4.7 driven by hand in the same sandbox) with write access to an empty, isolated folder, so it can run and fix its page. Projects, earlier results and every CLI's chat history and memory are hidden from it. gpt-6.2-astra, gpt-6.3-astra and the gemini-4 models have agent runs only.
- Pages are unmodified model output, except claude-opus-5: a duplicate `const BR` renamed.

```
python3 run.py [model ...]   # needs CLIProxyAPI on :8317, Cursor agent CLI
./native.sh codex gpt-6-astra  # agent lane (codex | cursor | agy); needs bubblewrap
python3 run.py --viewer      # rebuild index.html
```
