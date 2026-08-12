# Log File Analysis Tool

A Bash command line tool that scans a directory for `.log` and `.txt` files, extracts error messages, warning messages and user defined keywords using regular expressions, writes a timestamped summary report, and then archives every processed file into a compressed backup.

**Course:** CSEC-3355
**Project:** 4 — Log File Analysis
**Group:** Lambda

---

## Features

- Scans any directory the user chooses for `.log` and `.txt` files
- Extracts errors (`ERROR`, `FATAL`, `CRITICAL`, `SEVERE`, `EXCEPTION`, `ERR`)
- Extracts warnings (`WARN`, `WARNING`, `CAUTION`, `DEPRECATED`)
- Searches for any extra keywords supplied by the user
- Reports the line number of every match so problems are easy to locate
- Produces a timestamped report, so previous reports are never overwritten
- Moves the processed files into a backup folder and compresses it into a single archive
- Falls back from `zip` to `tar -czvf` automatically if `zip` is not installed

---

## Requirements

| Requirement | Notes |
|-------------|-------|
| Bash 4.0 or newer | Pre-installed on Linux, macOS and WSL |
| `grep`, `sed`, `tr`, `wc`, `date` | Standard GNU/Unix core utilities |
| `zip` (optional) | If missing, the script uses `tar` instead |

Check your Bash version with:

```bash
bash --version
```

---

## Installation

1. Clone the repository:

```bash
git clone https://github.com/CSEC-3355/Lambda.git
cd Lambda
```

2. Give the script execute permission. Without this step the shell replies `Permission denied`:

```bash
chmod +x log_analyzer.sh
```

3. Confirm the permission was applied. The `x` characters in the output mean the file is executable:

```bash
ls -l log_analyzer.sh
# -rwxr-xr-x  1 user  staff  8123 Aug  5 21:40 log_analyzer.sh
```

---

## Configuration

The patterns the tool searches for are declared as variables at the top of `log_analyzer.sh`. Edit them to match the log format of your own system:

```bash
error_regex="ERROR|ERR|FATAL|CRITICAL|SEVERE|EXCEPTION"
warning_regex="WARN|WARNING|CAUTION|DEPRECATED"
```

Each pattern is an extended regular expression. The pipe symbol `|` means OR, so adding a new term is simply a matter of appending `|YOURTERM` to the list.

The output folder names can be changed in the same block:

```bash
report_dir="reports"          # where the summary reports are written
backup_dir="backup_$timestamp"  # where processed files are moved
```

---

## Usage

### Interactive mode

Run the script with no arguments and it will prompt you for what it needs:

```bash
./log_analyzer.sh
```

```
====== Log File Analysis Tool ======
Enter the directory to scan: ./sample_logs
Enter keywords separated by commas (press Enter to skip): timeout,unauthorized
```

### Argument mode

Pass the directory and the keywords directly on the command line:

```bash
./log_analyzer.sh ./sample_logs "timeout,unauthorized"
```

### Options

| Option | Meaning |
|--------|---------|
| `-h`, `--help` | Show the help text and exit |
| `-k` | Keep the originals — copy the files into the backup instead of moving them |

```bash
./log_analyzer.sh -k /var/log "denied,failed"
```

---

## Usage example

Analysing the included sample folder:

```bash
$ chmod +x log_analyzer.sh
$ ./log_analyzer.sh ./sample_logs "timeout,unauthorized"

====== Log File Analysis Tool ======
Directory './sample_logs' verified.
Analyzing: ./sample_logs/server.log
Analyzing: ./sample_logs/application.log
Analyzing: ./sample_logs/notes.txt

----------------- ANALYSIS COMPLETE -----------------
 Files analyzed  : 3
 Errors found    : 7
 Warnings found  : 5
 Keyword matches : 4
 Report saved to : reports/log_report_2026-08-05_21-40-13.txt
-----------------------------------------------------
Archive created: backup_2026-08-05_21-40-13.zip
```

Sample of the generated report:

```
===========================================================
              LOG FILE ANALYSIS SUMMARY REPORT
===========================================================
Generated on   : Wed Aug  5 21:40:13 +03 2026
Scanned folder : ./sample_logs
Run by user    : student
Host machine   : lambda-vm
Keywords       : timeout,unauthorized
===========================================================

PER-FILE BREAKDOWN
-----------------------------------------------------------

FILE: server.log
  Total lines : 14
  Errors      : 4
  Warnings    : 3
  Keywords    : 3
  --- Error lines ---
    4:2026-08-05 09:14:02 ERROR Database connection refused on port 5432
    9:2026-08-05 09:16:44 FATAL Worker process terminated unexpectedly
```

---

## Output

After a run the working directory contains:

```
reports/
  log_report_2026-08-05_21-40-13.txt   <- the summary report
backup_2026-08-05_21-40-13.zip         <- the archived processed files
```

The archive holds every file that was analysed plus a copy of the report, so each run is fully self contained.

---

## How it works

| Stage | Function | What happens |
|-------|----------|--------------|
| 1 | `get_input` | Reads the directory and keywords using `read -p` if they were not passed as arguments |
| 2 | `validate_directory` | `if` / `elif` / `else` checks the path exists, is a directory and is readable |
| 3 | `build_keyword_regex` | `tr` converts `a,b` into the regex `a|b` |
| 4 | `resolve_run_id` | Appends `_1`, `_2` … if a run in the same second already claimed the name, so no report is ever overwritten |
| 5 | `write_report_header` | `mkdir -p` creates `reports/`, `>` starts the timestamped report file |
| 6 | `analyze_logs` | A `for` loop walks every `.log` and `.txt` file; `grep -Ewic` counts matches, `grep -Ewin` lists them with line numbers, `>>` appends them to the report |
| 7 | `write_report_summary` | Appends the overall totals |
| 8 | `archive_files` | `mkdir` creates the backup folder, `mv` moves the files in, `zip -r` (or `tar -czvf`) compresses it |

---

## Troubleshooting

| Message | Cause | Fix |
|---------|-------|-----|
| `Permission denied` | The script is not executable | `chmod +x log_analyzer.sh` |
| `Error: the path '...' does not exist` | Typo in the directory path | Check with `ls` |
| `Error: no permission to read '...'` | The folder belongs to another user | Re-run with `sudo`, or choose a readable folder |
| `No .log or .txt files were found` | The folder has no matching extensions | Confirm with `ls *.log *.txt` |
| `bad substitution` | An old Bash 3 build is in use | Run with `bash log_analyzer.sh` or upgrade Bash |

---

## Project structure

```
Lambda/
├── log_analyzer.sh      # the tool
├── README.md            # this file
├── sample_logs/         # demo data for the presentation
│   ├── server.log
│   ├── application.log
│   └── notes.txt
└── reports/             # created on the first run
```

---

## Team

| Member | Responsibility |
|--------|----------------|
| _(name)_ | Input handling and validation |
| _(name)_ | Analysis engine and regular expressions |
| _(name)_ | Reporting and archiving |
| _(name)_ | Testing and documentation |
