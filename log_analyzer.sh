#!/bin/bash
#
# log_analyzer.sh - Log File Analysis Tool
# CSEC-3355 Project 4 (Lambda)
#
# Scans a user-specified directory for .log and .txt files, extracts error
# messages, warning messages and user-defined keywords using grep + regular
# expressions, writes a timestamped summary report, then moves every processed
# file into a backup folder and compresses that folder into a single archive.
#
# Usage: ./log_analyzer.sh [DIRECTORY] [KEYWORDS]
#

# ---------------------------------------------------------------------------
# GLOBAL VARIABLES
# ---------------------------------------------------------------------------

# $1 and $2 are the positional parameters passed on the command line.
# If the user gives nothing, these start empty and we ask for them later.
directory="$1"
keywords="$2"

# Command substitution: $( ) runs the command and stores its output.
# %Y-%m-%d_%H-%M-%S produces something like 2026-08-05_21-40-13, which makes
# every report filename unique so old reports are never overwritten.
timestamp=$(date +%Y-%m-%d_%H-%M-%S)

# Folders and files created by the script.
# These are the starting values. resolve_run_id may add a numeric suffix to
# them if a report with the same timestamp already exists.
report_dir="reports"
run_id="$timestamp"
backup_dir="backup_$run_id"
report_file="$report_dir/log_report_$run_id.txt"

# Regular expressions used by grep.
# The pipe | means OR, so "ERROR|FATAL" matches either word.
error_regex="ERROR|ERR|FATAL|CRITICAL|SEVERE|EXCEPTION"
warning_regex="WARN|WARNING|CAUTION|DEPRECATED"

# Counters used to build the totals section of the report.
total_files=0
total_errors=0
total_warnings=0
total_keywords=0

# Array holding every file we actually processed, so we know what to archive.
processed_files=()

# Set to "yes" by the -k flag to copy files instead of moving them.
keep_originals="no"


# ---------------------------------------------------------------------------
# FUNCTION: usage
# Prints help text and exits. Called when the user passes -h or --help.
# ---------------------------------------------------------------------------
usage() {
    echo "Usage: $0 [-k] [DIRECTORY] [KEYWORDS]"
    echo
    echo "  DIRECTORY   Folder to scan for .log and .txt files."
    echo "  KEYWORDS    Comma separated words to search for, e.g. timeout,denied"
    echo "  -k          Keep the originals (copy into the backup instead of moving)."
    echo
    echo "If DIRECTORY or KEYWORDS are not supplied, the script asks for them."
    echo
    echo "Example:"
    echo "  $0 ./sample_logs \"timeout,unauthorized\""
    exit 0
}


# ---------------------------------------------------------------------------
# FUNCTION: get_input
# Collects the target directory and the keyword list from the user.
# read -p prints a prompt and stores the typed answer in a variable.
# ---------------------------------------------------------------------------
get_input() {
    # -z tests whether a string is empty (zero length).
    if [ -z "$directory" ]; then
        read -p "Enter the directory to scan: " directory
    fi

    if [ -z "$keywords" ]; then
        read -p "Enter keywords separated by commas (press Enter to skip): " keywords
    fi
}


# ---------------------------------------------------------------------------
# FUNCTION: validate_directory
# Uses if / elif / else to make sure the path the user typed is usable before
# any analysis starts. Exits with a non-zero status code on failure.
# ---------------------------------------------------------------------------
validate_directory() {
    if [ -z "$directory" ]; then
        echo "Error: no directory was given."
        exit 1
    elif [ ! -e "$directory" ]; then
        # -e is true when the path exists at all (file or folder).
        echo "Error: the path '$directory' does not exist."
        exit 1
    elif [ ! -d "$directory" ]; then
        # -d is true only when the path is a directory.
        echo "Error: '$directory' exists but it is not a directory."
        exit 1
    elif [ ! -r "$directory" ]; then
        # -r is true when the current user has read permission.
        echo "Error: no permission to read '$directory'."
        exit 1
    else
        echo "Directory '$directory' verified."
    fi
}


# ---------------------------------------------------------------------------
# FUNCTION: build_keyword_regex
# Turns the comma separated list the user typed ("timeout,denied") into a
# regex alternation that grep understands ("timeout|denied").
# tr translates one character into another.
# ---------------------------------------------------------------------------
build_keyword_regex() {
    if [ -n "$keywords" ]; then
        keyword_regex=$(echo "$keywords" | tr ',' '|' | tr -d ' ')
    else
        keyword_regex=""
    fi
}


# ---------------------------------------------------------------------------
# FUNCTION: resolve_run_id
# The timestamp is only accurate to the second, so two runs started inside the
# same second would produce identical filenames and the second run would
# silently overwrite the first. This loop appends _1, _2 and so on until a
# free name is found, which guarantees that no report or archive is ever lost.
# ---------------------------------------------------------------------------
resolve_run_id() {
    mkdir -p "$report_dir"

    counter=1
    while [ -e "$report_dir/log_report_$run_id.txt" ] \
       || [ -e "backup_$run_id.zip" ] \
       || [ -e "backup_$run_id.tar.gz" ]; do
        run_id="${timestamp}_$counter"
        counter=$((counter + 1))
    done

    report_file="$report_dir/log_report_$run_id.txt"
    backup_dir="backup_$run_id"
}


# ---------------------------------------------------------------------------
# FUNCTION: write_report_header
# Creates the reports folder and writes the top of the report.
# The single > symbol redirects output into a NEW file (overwriting it),
# while >> appends to the end of an existing file.
# ---------------------------------------------------------------------------
write_report_header() {
    mkdir -p "$report_dir"

    # First line uses > so the file is created fresh.
    echo "===========================================================" > "$report_file"
    echo "              LOG FILE ANALYSIS SUMMARY REPORT" >> "$report_file"
    echo "===========================================================" >> "$report_file"
    echo "Generated on   : $(date)" >> "$report_file"
    echo "Scanned folder : $directory" >> "$report_file"
    echo "Run by user    : $(whoami)" >> "$report_file"
    echo "Host machine   : $(hostname)" >> "$report_file"

    if [ -n "$keyword_regex" ]; then
        echo "Keywords       : $keywords" >> "$report_file"
    else
        echo "Keywords       : (none supplied)" >> "$report_file"
    fi

    echo "===========================================================" >> "$report_file"
    echo "" >> "$report_file"
}


# ---------------------------------------------------------------------------
# FUNCTION: analyze_logs
# The core of the program. A for loop walks through every .log and .txt file
# in the chosen directory and grep pulls the interesting lines out of each one.
# ---------------------------------------------------------------------------
analyze_logs() {
    # nullglob makes an unmatched pattern expand to nothing instead of being
    # left as the literal text "*.log", which would break the loop.
    shopt -s nullglob

    echo "PER-FILE BREAKDOWN" >> "$report_file"
    echo "-----------------------------------------------------------" >> "$report_file"

    # The for loop iterates over both extensions in a single pass.
    for file in "$directory"/*.log "$directory"/*.txt; do

        # -f is true when the path is a regular file (not a folder or link).
        if [ ! -f "$file" ]; then
            continue
        fi

        echo "Analyzing: $file"

        # grep options used below:
        #   -E  extended regular expressions, so | works without escaping
        #   -w  match whole words only, so "ERROR" does not match "TERRORISM"
        #   -i  ignore upper/lower case
        #   -c  print only the count of matching lines
        #   -n  print the line number in front of each match
        error_count=$(grep -Ewic "$error_regex" "$file")
        warning_count=$(grep -Ewic "$warning_regex" "$file")

        # wc -l counts the lines in the file. On some systems wc pads its
        # output with leading spaces, so tr -d removes them to keep the
        # report columns aligned.
        line_count=$(wc -l < "$file" | tr -d ' ')

        # Keyword counting only happens if the user actually supplied keywords.
        if [ -n "$keyword_regex" ]; then
            keyword_count=$(grep -Ewic "$keyword_regex" "$file")
        else
            keyword_count=0
        fi

        # Write this file's section into the report.
        echo "" >> "$report_file"
        echo "FILE: $(basename "$file")" >> "$report_file"
        echo "  Total lines : $line_count" >> "$report_file"
        echo "  Errors      : $error_count" >> "$report_file"
        echo "  Warnings    : $warning_count" >> "$report_file"
        echo "  Keywords    : $keyword_count" >> "$report_file"

        # Only print the matching lines when there is something to show.
        if [ "$error_count" -gt 0 ]; then
            echo "  --- Error lines ---" >> "$report_file"
            grep -Ewin "$error_regex" "$file" | sed 's/^/    /' >> "$report_file"
        fi

        if [ "$warning_count" -gt 0 ]; then
            echo "  --- Warning lines ---" >> "$report_file"
            grep -Ewin "$warning_regex" "$file" | sed 's/^/    /' >> "$report_file"
        fi

        if [ "$keyword_count" -gt 0 ]; then
            echo "  --- Keyword matches ---" >> "$report_file"
            grep -Ewin "$keyword_regex" "$file" | sed 's/^/    /' >> "$report_file"
        fi

        # Update the running totals. $(( )) performs arithmetic.
        total_files=$((total_files + 1))
        total_errors=$((total_errors + error_count))
        total_warnings=$((total_warnings + warning_count))
        total_keywords=$((total_keywords + keyword_count))

        # Remember this file so archive_files knows what to back up.
        processed_files+=("$file")
    done

    shopt -u nullglob
}


# ---------------------------------------------------------------------------
# FUNCTION: write_report_summary
# Appends the totals section to the bottom of the report.
# ---------------------------------------------------------------------------
write_report_summary() {
    echo "" >> "$report_file"
    echo "===========================================================" >> "$report_file"
    echo "OVERALL TOTALS" >> "$report_file"
    echo "-----------------------------------------------------------" >> "$report_file"
    echo "  Files analyzed   : $total_files" >> "$report_file"
    echo "  Errors found     : $total_errors" >> "$report_file"
    echo "  Warnings found   : $total_warnings" >> "$report_file"
    echo "  Keyword matches  : $total_keywords" >> "$report_file"
    echo "===========================================================" >> "$report_file"
    echo "End of report." >> "$report_file"
}


# ---------------------------------------------------------------------------
# FUNCTION: archive_files
# Creates a backup folder, moves (or copies) every processed file into it and
# compresses the folder into one archive.
# The project brief asks for a ZIP file, so zip is used when it is installed.
# If zip is not available the script falls back to tar -czvf (.tar.gz), which
# is present on every Linux and macOS system by default.
# ---------------------------------------------------------------------------
archive_files() {
    # ${#array[@]} gives the number of elements in the array.
    if [ "${#processed_files[@]}" -eq 0 ]; then
        echo "Nothing to archive: no files were processed."
        return
    fi

    # mkdir -p creates the folder and does not complain if it already exists.
    mkdir -p "$backup_dir"

    for file in "${processed_files[@]}"; do
        if [ "$keep_originals" = "yes" ]; then
            cp "$file" "$backup_dir/"
        else
            mv "$file" "$backup_dir/"
        fi
    done

    # A copy of the report goes into the backup so the archive is self-contained.
    cp "$report_file" "$backup_dir/"

    # command -v checks whether a program exists on this system.
    if command -v zip > /dev/null 2>&1; then
        archive_name="$backup_dir.zip"
        # -r recurses into the folder, -q keeps the output quiet.
        zip -r "$archive_name" "$backup_dir" > /dev/null
    else
        archive_name="$backup_dir.tar.gz"
        # tar options:
        #   -c create a new archive
        #   -z compress it with gzip
        #   -v verbose, list each file as it is added
        #   -f the next argument is the archive filename
        tar -czvf "$archive_name" "$backup_dir"
    fi

    # -f confirms the archive was really created before deleting the folder.
    if [ -f "$archive_name" ]; then
        rm -rf "$backup_dir"
        echo "Archive created: $archive_name"
    else
        echo "Warning: the archive was not created. Files are left in $backup_dir"
    fi
}


# ---------------------------------------------------------------------------
# FUNCTION: print_console_summary
# Shows the same totals on screen so the user gets instant feedback.
# ---------------------------------------------------------------------------
print_console_summary() {
    echo ""
    echo "----------------- ANALYSIS COMPLETE -----------------"
    echo " Files analyzed  : $total_files"
    echo " Errors found    : $total_errors"
    echo " Warnings found  : $total_warnings"
    echo " Keyword matches : $total_keywords"
    echo " Report saved to : $report_file"
    echo "-----------------------------------------------------"
}


# ---------------------------------------------------------------------------
# FUNCTION: main
# Controls the order in which everything runs.
# ---------------------------------------------------------------------------
main() {
    echo "====== Log File Analysis Tool ======"

    get_input
    validate_directory
    build_keyword_regex
    resolve_run_id
    write_report_header
    analyze_logs

    # If the loop never found a matching file there is no point continuing.
    if [ "$total_files" -eq 0 ]; then
        echo "No .log or .txt files were found in '$directory'."
        echo "No .log or .txt files were found." >> "$report_file"
        exit 0
    fi

    write_report_summary
    print_console_summary
    archive_files
}


# ---------------------------------------------------------------------------
# ARGUMENT HANDLING
# Runs before main so flags such as -h and -k are picked up first.
# ---------------------------------------------------------------------------
if [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
    usage
fi

if [ "$1" = "-k" ]; then
    keep_originals="yes"
    # shift discards $1 so the directory becomes $1 again.
    shift
    directory="$1"
    keywords="$2"
fi

# Start the program.
main
