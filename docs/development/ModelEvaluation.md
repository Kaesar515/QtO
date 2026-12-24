# Testing note suggestions

I tested two parts of the note processor separately. Could the model preserve what the writer meant? Could the app reliably read the answer?

## Keep the examples fixed

I used a German observation and an English note with two tasks and date phrases. The observation helped check whether the model would keep the original language and leave a simple observation alone. The actionable note tested whether it could separate two tasks without losing either date.

I ran the same notes with the app's instructions and a shorter version that explicitly requested the original language, dates and six JSON keys. I tried each with reasoning enabled and disabled. The desktop runs used LiteRT-LM on Windows, four CPU threads, greedy decoding, a 2,048-token context and a 512-token output limit.

## Inspect failures before changing the prompt

One response put valid JSON inside a Markdown code block. Checking the raw answer first and then removing the formatting showed why the parser rejected it. Another response classified tasks as a routine. Removing formatting could never fix that error.

I also checked the text by hand. A response could preserve the German words and still miss a capitalization error. That distinction matters when the app presents the result as a refined note.

These examples helped me diagnose failures. The rewritten prompt changed several things at once, so I couldn't attribute a change to length alone. The desktop checks don't establish phone performance or accuracy across languages.
