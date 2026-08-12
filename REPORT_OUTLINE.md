# Report Outline — Log File Analysis Tool

**Read this first.** The brief says the report must be written entirely by you and checked with IThenticate at a 5% similarity threshold. This file is deliberately a *skeleton with questions*, not draft prose. Do not paste sentences from it into the report — answer the questions in your own words instead. Anything phrased as a full sentence here should be rewritten before it reaches the report.

Suggested length: 8–12 pages. Marks available: 5 of 15.

---

## Section 1 — Title page

Items to include:
- Project title, course code CSEC-3355, group name Lambda
- All four member names and student IDs
- Submission date (deadline: 8 August 2026)
- GitHub repository URL

---

## Section 2 — Introduction (roughly ½ page)

Questions to answer in your own words:
- What problem do large log files create for a system administrator?
- Why is reading them by hand impractical at scale?
- What does your tool do, stated in two or three sentences?
- Which language did the group pick from the three allowed options, and why?

Points you can draw on for the language justification:
- Bash is present on every Linux and macOS system with no runtime to install
- Log analysis is fundamentally text processing, which is what the Unix toolchain was built for
- `grep`, `sed`, `tr` and `tar` are already available, so no external dependencies are needed
- The course material covered Bash directly, so the implementation matches what was taught

---

## Section 3 — Requirements analysis (roughly 1 page)

Restate the brief as a checklist in your own phrasing, then map each requirement to where it is met.

| Requirement from the brief | Where it is satisfied |
|---|---|
| Scan a user-specified directory | `get_input`, `validate_directory` |
| Find all `.log` and `.txt` files | `for` loop inside `analyze_logs` |
| Read and analyse contents | `grep` calls inside `analyze_logs` |
| Extract errors, warnings, keywords | `error_regex`, `warning_regex`, `keyword_regex` |
| Use string manipulation or regex | Extended regular expressions passed to `grep -E` |
| Summary report in CSV or timestamped text | `write_report_header`, `write_report_summary` |
| Move processed files to a backup folder | `mv` loop inside `archive_files` |
| Compress into a ZIP file | `zip -r`, with `tar -czvf` as the fallback |

Write a short paragraph explaining that you chose the timestamped text format over CSV, and say why. Ideas to build that argument from:
- The report contains multi-line evidence (the matched log lines themselves), which does not fit a flat CSV row cleanly
- Text output is directly readable in a terminal without a spreadsheet
- A timestamp in the filename means consecutive runs never overwrite one another

---

## Section 4 — Design and architecture (roughly 2 pages)

### 4.1 Why the code is split into functions

Discuss:
- Each function has a single responsibility, so a fault can be traced to one block
- `main` reads as a summary of the whole program flow
- Functions can be tested individually by calling them from an interactive shell
- Group work is easier to divide when the boundaries are explicit

### 4.2 Execution flow

Draw a flowchart. The sequence to represent:

```
Start
  -> parse command line flags (-h, -k)
  -> get_input          (read -p if arguments are missing)
  -> validate_directory (if / elif / else)
  -> build_keyword_regex (tr converts commas to pipes)
  -> resolve_run_id      (adds _1, _2 if the timestamp is already taken)
  -> write_report_header (mkdir -p, then >)
  -> analyze_logs        (for loop, grep, >>)
  -> any files found?  --no--> report "nothing found" and exit
  -> write_report_summary
  -> print_console_summary
  -> archive_files       (mkdir, mv, zip or tar)
End
```

### 4.3 Function reference table

Fill in the third column yourself with one sentence per function.

| Function | Called by | What it does |
|---|---|---|
| `usage` | flag handler | |
| `get_input` | `main` | |
| `validate_directory` | `main` | |
| `build_keyword_regex` | `main` | |
| `resolve_run_id` | `main` | |
| `write_report_header` | `main` | |
| `analyze_logs` | `main` | |
| `write_report_summary` | `main` | |
| `print_console_summary` | `main` | |
| `archive_files` | `main` | |

---

## Section 5 — Implementation details (roughly 3 pages, the largest section)

For each item below: show the code snippet, then explain in your own words what it does and why that choice was made. This is the section the examiner will probe during the viva, so make sure every member can defend it.

### 5.1 Shebang

```bash
#!/bin/bash
```
Explain what the two-character `#!` sequence tells the kernel, and why the interpreter path is written out in full.

### 5.2 Variables and positional parameters

```bash
directory="$1"
keywords="$2"
```
Explain what `$1` and `$2` hold. Explain why every expansion in the script is wrapped in double quotes — what breaks when a path contains a space.

### 5.3 Command substitution

```bash
timestamp=$(date +%Y-%m-%d_%H-%M-%S)
report_file="$report_dir/log_report_$timestamp.txt"
```
Explain that `$( )` runs the command and substitutes its output. Explain the format string, and why colons were avoided in the time portion (they are awkward in filenames on some systems).

### 5.4 User input with `read -p`

```bash
if [ -z "$directory" ]; then
    read -p "Enter the directory to scan: " directory
fi
```
Explain the role of `-p`, and why the prompt only fires when the argument is missing — the script stays usable both interactively and from another script or a cron job.

### 5.5 Conditionals

```bash
if [ -z "$directory" ]; then
elif [ ! -e "$directory" ]; then
elif [ ! -d "$directory" ]; then
elif [ ! -r "$directory" ]; then
else
```
Build a small table of the test operators used and what each one checks: `-z`, `-e`, `-d`, `-r`, `-f`, `-gt`, `-eq`. Explain what `!` does. Explain why the checks are ordered from most general to most specific, and why the script exits with a non-zero status on failure.

### 5.6 The `for` loop

```bash
for file in "$directory"/*.log "$directory"/*.txt; do
```
Explain how the shell expands the glob before the loop begins. Explain what `shopt -s nullglob` prevents — describe what the loop body would receive without it. Explain why `[ ! -f "$file" ]` with `continue` is still kept as a guard.

### 5.7 Regular expressions and `grep`

```bash
error_regex="ERROR|ERR|FATAL|CRITICAL|SEVERE|EXCEPTION"
error_count=$(grep -Ewic "$error_regex" "$file")
grep -Ewin "$error_regex" "$file" | sed 's/^/    /' >> "$report_file"
```

Explain each flag separately:

| Flag | Purpose |
|---|---|
| `-E` | |
| `-w` | |
| `-i` | |
| `-c` | |
| `-n` | |

Then explain the regex itself: the alternation operator `|`, and why `-E` is required for it to work without backslash escaping. Give a worked example of why `-w` matters — a substring case where the match would be wrong without it. Explain what the `sed` command does to the output and why the report is indented.

### 5.8 Turning keywords into a pattern

```bash
keyword_regex=$(echo "$keywords" | tr ',' '|' | tr -d ' ')
```
Explain the pipeline: what the first `tr` converts, what `-d` deletes, and why stripping spaces prevents a failed match when the user types `a, b`.

### 5.9 Output redirection

```bash
echo "..." >  "$report_file"   # first line
echo "..." >> "$report_file"   # every line after
```
Explain the difference between `>` and `>>`, and why the header must use `>` exactly once. Mention `2>&1` and `/dev/null` in the `command -v` check, and say what each does.

### 5.10 Arithmetic and arrays

```bash
total_errors=$((total_errors + error_count))
processed_files+=("$file")
```
Explain `$(( ))`. Explain why an array is used to record processed files rather than re-globbing the directory during archiving — the files have moved by then.

### 5.11 Guaranteeing a unique run name

```bash
while [ -e "$report_dir/log_report_$run_id.txt" ] \
   || [ -e "backup_$run_id.zip" ] \
   || [ -e "backup_$run_id.tar.gz" ]; do
    run_id="${timestamp}_$counter"
    counter=$((counter + 1))
done
```
Explain the `while` loop and the `\` line continuation. Explain the `||` operator joining the three tests. This block exists because of a defect the group found during testing — describe it in section 6 and cross-reference it here.

### 5.12 Archiving

```bash
mkdir -p "$backup_dir"
mv "$file" "$backup_dir/"
zip -r "$archive_name" "$backup_dir"
tar -czvf "$archive_name" "$backup_dir"
```

Explain:
- What `-p` does for `mkdir` and why it makes the script safe to re-run
- Every `tar` flag: `-c`, `-z`, `-v`, `-f`, and why `-f` must come last in the cluster
- Every `zip` flag: `-r`
- Why the brief's ZIP requirement is the default, and why `tar -czvf` exists as a fallback — `command -v` tests whether `zip` is installed
- Why the backup folder is only deleted after `[ -f "$archive_name" ]` confirms the archive exists

---

## Section 6 — Testing (roughly 1½ pages)

Present a test table. Run each case yourself and paste the real output as a screenshot.

| # | Test case | Input | Expected result | Pass/Fail |
|---|---|---|---|---|
| 1 | Normal run with keywords | `./log_analyzer.sh ./sample_logs "timeout,unauthorized"` | Report and archive created | |
| 2 | Interactive prompts | `./log_analyzer.sh` then type answers | Both prompts appear | |
| 3 | Directory does not exist | `./log_analyzer.sh /no/such/path` | Error message, exit code 1 | |
| 4 | Path is a file, not a folder | `./log_analyzer.sh README.md` | "not a directory" message | |
| 5 | Empty folder | `mkdir empty && ./log_analyzer.sh empty` | "No .log or .txt files" | |
| 6 | No keywords supplied | Press Enter at the keyword prompt | Errors and warnings still counted | |
| 7 | Filename containing a space | Create `my log.log` | Handled without splitting | |
| 8 | Keep-originals flag | `./log_analyzer.sh -k ./sample_logs "error"` | Originals remain in place | |
| 9 | Help flag | `./log_analyzer.sh -h` | Usage text, then exit | |
| 10 | Missing execute permission | `chmod -x` then run | `Permission denied` | |

Add an eleventh case, because it is the one that exposed a real bug:

| # | Test case | Input | Expected result | Pass/Fail |
|---|---|---|---|---|
| 11 | Several runs inside one second | The loop below | Every run keeps its own report and archive | |

```bash
for i in 1 2 3 4; do
    cp -r sample_logs "/tmp/c$i"
    ./log_analyzer.sh "/tmp/c$i" "timeout" > /dev/null
done
ls reports/ backup_*
```

### The defect the group found

Write this up in your own words — a described-and-fixed defect earns more credit than a clean sweep. The facts:

- **Symptom:** four consecutive runs produced only two reports and two archives. Two runs had silently vanished.
- **Cause:** the filename timestamp is only precise to the second (`date +%Y-%m-%d_%H-%M-%S`). Runs that started inside the same second built the same filename, and `>` overwrote the earlier report while `zip` replaced the earlier archive. No error was printed, which is what made it dangerous.
- **Why it was not caught earlier:** a single manual run always looks correct. Only the automated loop in test 11 ran the script fast enough to collide.
- **Fix:** the `resolve_run_id` function checks whether the report or the archive name is already taken and appends `_1`, `_2` and so on until a free name is found.
- **Re-test:** four rapid runs now yield four reports and four archives.

A second, smaller defect worth a sentence: `wc -l` pads its output with leading spaces on macOS, which made the `Total lines` column print as `Total lines :       11`. Piping through `tr -d ' '` removed the padding.

You can also discuss the `nullglob` handling and the quoting of every path expansion as defensive choices made for the same reason.

Verify the exit status of a run with:

```bash
echo $?
```

---

## Section 7 — Limitations and future work (roughly ½ page)

Honest limitations to discuss:
- Only two file extensions are scanned; subdirectories are not traversed (`find` would be needed for recursion)
- Each file is read three times, once per pattern — a single `awk` pass would be faster on very large files
- The report is plain text only; CSV, JSON or HTML output could be added as a flag
- No severity ranking, and no time-window filter such as "errors in the last hour"
- Multi-line stack traces are counted as separate lines rather than one event
- No email or webhook alert when the error count crosses a threshold

---

## Section 8 — Conclusion (roughly ¼ page)

- What the tool achieves against the original brief
- Which specific shell concepts the group learned by building it
- One sentence on what you would do differently with more time

---

## Section 9 — References

Cite properly in your university's required style:
- GNU Bash Reference Manual
- GNU Grep manual
- POSIX specification for `tar`
- Any Stack Overflow answer or tutorial you actually used

---

## Section 10 — Appendix

- Full source listing of `log_analyzer.sh` with line numbers
- A complete generated report from a real run
- Screenshot of the GitHub repository showing all four members' commits

---

## Plagiarism checklist before you submit

- [ ] No sentence in the report was copied from this outline
- [ ] No sentence was copied from the README
- [ ] Code comments are quoted as code blocks, not as body prose
- [ ] Quoted manual text is short, in quotation marks, and cited
- [ ] Each member wrote their own sections rather than one person writing all four
- [ ] Run through IThenticate before the deadline; target is under 5%

---

## Presentation notes (7–15 minutes, separate deliverable)

Suggested split, roughly two minutes each:

1. Problem and why Bash — member 1
2. Architecture and flowchart — member 2
3. Live demo on `sample_logs/`, then open the generated report — member 3
4. Regex and archiving internals — member 4
5. Limitations, future work, questions — all

Demo safety: copy `sample_logs/` to a scratch folder before presenting, since the default run moves the files into the archive. Have a report from a previous successful run open in a second terminal tab as a backup in case the live run fails.
