#!/usr/bin/env bash
#
# File Compression & Extraction Manager
# Operating Systems (CSC 355) semester project
# A menu-driven Bash utility for Ubuntu Linux.
#
# Supported formats: .zip  .tar  .tar.gz / .tgz  .gz
#
# Run with:  ./src/file_manager.sh   (do NOT use sudo)

# set -u: treat use of an undefined variable as an error (catches typos).
set -u

# ----------------------------------------------------------------------
# 1. CONFIGURATION: where the application keeps its files
# ----------------------------------------------------------------------
APP_NAME="File Compression & Extraction Manager"
BASE_DIR="$HOME/FileCompressionManager"
ARCHIVE_DIR="$BASE_DIR/archives"
EXTRACT_DIR="$BASE_DIR/extracted"
LOG_DIR="$BASE_DIR/logs"
LOG_FILE="$LOG_DIR/history.log"

# Create the application folders if they do not exist yet.
mkdir -p "$ARCHIVE_DIR" "$EXTRACT_DIR" "$LOG_DIR"

# ----------------------------------------------------------------------
# 2. SAFETY CHECKS AT START-UP
# ----------------------------------------------------------------------
check_not_root() {
    # EUID is the effective user ID; 0 means root (administrator).
    if (( EUID == 0 )); then
        echo "Please do not run this program as root or with sudo."
        echo "Normal archive work does not need administrator rights."
        exit 1
    fi
}

check_dependencies() {
    local missing=0 cmd
    for cmd in zip unzip tar gzip find du stat numfmt; do
        # command -v succeeds if the command exists; output is discarded.
        if ! command -v "$cmd" > /dev/null 2>&1; then
            echo "Missing required command: $cmd"
            missing=1
        fi
    done
    if (( missing == 1 )); then
        echo "Install with: sudo apt install -y zip unzip tar gzip coreutils findutils"
        exit 1
    fi
}

# ----------------------------------------------------------------------
# 3. HELPER FUNCTIONS (small reusable building blocks)
# ----------------------------------------------------------------------
pause_screen() {
    echo
    read -r -p "Press Enter to continue..." _ || true
}

log_action() {
    # Usage: log_action "message"   (appends one timestamped line)
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" >> "$LOG_FILE"
}

expand_path() {
    # read does not expand "~", and users often paste paths inside quotes.
    # This converts "~/x" to "/home/user/x" and strips one pair of quotes.
    local p="$1"
    p="${p#\"}"; p="${p%\"}"
    p="${p#\'}"; p="${p%\'}"
    if [[ "$p" == "~" ]]; then
        p="$HOME"
    elif [[ "$p" == "~/"* ]]; then
        p="$HOME/${p:2}"
    fi
    printf '%s' "$p"
}

abs_path() {
    # Print the absolute version of an existing file or directory path.
    local dir
    if [[ -d "$1" ]]; then
        (cd "$1" && pwd)
    else
        dir="$(cd "$(dirname "$1")" && pwd)"
        printf '%s/%s\n' "$dir" "$(basename "$1")"
    fi
}

valid_input_path() {
    [[ -e "$1" ]]
}

valid_name() {
    # Archive name must be non-empty, contain no "/", and not start with ".".
    [[ -n "$1" && "$1" != */* && "$1" != .* ]]
}

confirm_overwrite() {
    local target="$1" answer
    if [[ -e "$target" ]]; then
        read -r -p "Target already exists. Overwrite? (y/n): " answer
        [[ "$answer" == "y" || "$answer" == "Y" ]]
    else
        return 0
    fi
}

show_archive_summary() {
    local archive="$1" bytes
    bytes=$(stat -c '%s' "$archive")
    echo "Archive path: $archive"
    echo "Archive size: $bytes bytes ($(numfmt --to=iec "$bytes"))"
}

# ----------------------------------------------------------------------
# 4. CREATING ARCHIVES (menu options 1-4)
# ----------------------------------------------------------------------
compress_files_zip() {
    echo
    echo "ZIP compression"
    read -r -p "Enter output archive name (without .zip): " name
    valid_name "$name" || { echo "Invalid name (empty, contains '/', or starts with '.')."; return; }

    local output="$ARCHIVE_DIR/${name}.zip"
    confirm_overwrite "$output" || { echo "Cancelled."; return; }

    echo "Enter file paths one by one. Type DONE when finished."
    local -a files=()
    local -a names=()
    local path base existing duplicate
    while true; do
        read -r -p "File path (or DONE): " path || break
        [[ "${path^^}" == "DONE" ]] && break
        path="$(expand_path "$path")"
        if [[ ! -f "$path" ]]; then
            echo "Not a regular file or path not found: $path"
            continue
        fi
        # zip -j drops folder names, so two files with the same name would clash.
        base="$(basename "$path")"
        duplicate=0
        for existing in "${names[@]}"; do
            [[ "$existing" == "$base" ]] && duplicate=1
        done
        if (( duplicate == 1 )); then
            echo "A file named '$base' was already added. Skipped to avoid a name clash."
            continue
        fi
        files+=("$path")
        names+=("$base")
    done

    if (( ${#files[@]} == 0 )); then
        echo "No valid files selected."
        return
    fi

    # Build in a temporary file first, then rename. zip would otherwise
    # UPDATE an existing archive instead of replacing it.
    local tmp="${output%.zip}.partial.zip"
    rm -f -- "$tmp"
    if zip -j "$tmp" "${files[@]}" && mv -f -- "$tmp" "$output"; then
        echo "Created ZIP archive containing ${#files[@]} file(s)."
        show_archive_summary "$output"
        log_action "ZIP created: $output (${#files[@]} file(s))"
    else
        rm -f -- "$tmp"
        echo "ZIP creation failed."
        log_action "ZIP creation FAILED: $output"
    fi
}

compress_folder_zip() {
    echo
    echo "Folder to ZIP"
    local folder name
    read -r -p "Enter folder path: " folder
    folder="$(expand_path "$folder")"
    if [[ ! -d "$folder" ]]; then
        echo "Folder not found."
        return
    fi
    folder="$(abs_path "$folder")"
    if [[ "$folder" == "/" ]]; then
        echo "Refusing to archive the whole file system root."
        return
    fi

    read -r -p "Enter output archive name (without .zip): " name
    valid_name "$name" || { echo "Invalid name (empty, contains '/', or starts with '.')."; return; }
    local output="$ARCHIVE_DIR/${name}.zip"
    confirm_overwrite "$output" || { echo "Cancelled."; return; }

    local tmp="${output%.zip}.partial.zip"
    rm -f -- "$tmp"
    # cd into the parent so the ZIP stores "folder/..." and not the full path.
    # The ( ) runs in a subshell, so our own working directory is unchanged.
    # -r means recursive; the directory structure is preserved.
    if (cd "$(dirname "$folder")" && zip -r "$tmp" "$(basename "$folder")") \
        && mv -f -- "$tmp" "$output"; then
        echo "Folder archived."
        show_archive_summary "$output"
        log_action "Folder ZIP created: $output (from $folder)"
    else
        rm -f -- "$tmp"
        echo "Folder ZIP creation FAILED."
        log_action "Folder ZIP creation FAILED: $output"
    fi
}

create_tar_archive() {
    echo
    echo "Create TAR archive"
    local source name
    read -r -p "Enter an existing file or folder path: " source
    source="$(expand_path "$source")"
    if ! valid_input_path "$source"; then
        echo "Path does not exist."
        return
    fi
    source="$(abs_path "$source")"
    if [[ "$source" == "/" ]]; then
        echo "Refusing to archive the whole file system root."
        return
    fi

    read -r -p "Enter output archive name (without .tar): " name
    valid_name "$name" || { echo "Invalid name (empty, contains '/', or starts with '.')."; return; }
    local output="$ARCHIVE_DIR/${name}.tar"
    confirm_overwrite "$output" || { echo "Cancelled."; return; }

    local tmp="${output}.partial"
    rm -f -- "$tmp"
    # -c create, -f file name, -C change directory first (keeps paths short).
    if tar -cf "$tmp" -C "$(dirname "$source")" "$(basename "$source")" \
        && mv -f -- "$tmp" "$output"; then
        echo "TAR archive created."
        show_archive_summary "$output"
        log_action "TAR created: $output (from $source)"
    else
        rm -f -- "$tmp"
        echo "TAR creation FAILED."
        log_action "TAR creation FAILED: $output"
    fi
}

create_targz_archive() {
    echo
    echo "Create TAR.GZ archive"
    local source name
    read -r -p "Enter an existing file or folder path: " source
    source="$(expand_path "$source")"
    if ! valid_input_path "$source"; then
        echo "Path does not exist."
        return
    fi
    source="$(abs_path "$source")"
    if [[ "$source" == "/" ]]; then
        echo "Refusing to archive the whole file system root."
        return
    fi

    read -r -p "Enter output archive name (without .tar.gz): " name
    valid_name "$name" || { echo "Invalid name (empty, contains '/', or starts with '.')."; return; }
    local output="$ARCHIVE_DIR/${name}.tar.gz"
    confirm_overwrite "$output" || { echo "Cancelled."; return; }

    local tmp="${output}.partial"
    rm -f -- "$tmp"
    # -z adds gzip compression.
    if tar -czf "$tmp" -C "$(dirname "$source")" "$(basename "$source")" \
        && mv -f -- "$tmp" "$output"; then
        echo "TAR.GZ archive created."
        show_archive_summary "$output"
        log_action "TAR.GZ created: $output (from $source)"
    else
        rm -f -- "$tmp"
        echo "TAR.GZ creation FAILED."
        log_action "TAR.GZ creation FAILED: $output"
    fi
}

# ----------------------------------------------------------------------
# 5. EXTRACTING AND VIEWING (menu options 5-6)
# ----------------------------------------------------------------------
choose_extraction_destination() {
    # Prompts go to the screen (read -p uses stderr); only the final path is
    # printed to stdout so the caller can capture it with $( ).
    local destination
    read -r -p "Enter destination directory (default: $EXTRACT_DIR): " destination
    destination="$(expand_path "${destination:-$EXTRACT_DIR}")"
    mkdir -p "$destination" || return 1
    printf '%s' "$destination"
}

list_entries() {
    # Print one archive entry name per line (zip / tar / tar.gz only).
    case "$1" in
        *.zip)          unzip -Z1 "$1" ;;
        *.tar)          tar -tf "$1" ;;
        *.tar.gz|*.tgz) tar -tzf "$1" ;;
    esac
}

destination_has_conflicts() {
    # Success (0) if any FILE from the archive already exists in destination.
    local archive="$1" dest="$2" entry
    while IFS= read -r entry; do
        if [[ -e "$dest/$entry" && ! -d "$dest/$entry" ]]; then
            return 0
        fi
    done < <(list_entries "$archive" 2> /dev/null)
    return 1
}

extract_archive() {
    echo
    echo "Extract archive"
    local archive destination answer status=0 overwrite="n" out
    read -r -p "Enter archive path: " archive
    archive="$(expand_path "$archive")"
    if [[ ! -f "$archive" ]]; then
        echo "Archive file not found."
        return
    fi

    # Check the format BEFORE creating any destination folder.
    case "$archive" in
        *.zip|*.tar|*.tar.gz|*.tgz|*.gz) ;;
        *)
            echo "Unsupported format. Supported: .zip, .tar, .tar.gz, .tgz, .gz"
            return
            ;;
    esac

    destination="$(choose_extraction_destination)" || {
        echo "Could not create or use that destination folder."
        return
    }

    # Ask before replacing files that already exist (ZIP/TAR/TAR.GZ only).
    case "$archive" in
        *.zip|*.tar|*.tar.gz|*.tgz)
            if destination_has_conflicts "$archive" "$destination"; then
                echo "Some files from this archive already exist in the destination."
                read -r -p "Overwrite them? (y = overwrite, n = keep existing files): " answer
                [[ "$answer" == "y" || "$answer" == "Y" ]] && overwrite="y"
            fi
            ;;
    esac

    # IMPORTANT: *.tar.gz must be tested BEFORE *.gz, because case uses the
    # first pattern that matches and "x.tar.gz" also matches "*.gz".
    case "$archive" in
        *.zip)
            if [[ "$overwrite" == "y" ]]; then
                unzip -o "$archive" -d "$destination"
            else
                unzip -n "$archive" -d "$destination"
            fi
            status=$?
            ;;
        *.tar)
            if [[ "$overwrite" == "y" ]]; then
                tar -xf "$archive" -C "$destination"
            else
                tar --skip-old-files -xf "$archive" -C "$destination"
            fi
            status=$?
            ;;
        *.tar.gz|*.tgz)
            if [[ "$overwrite" == "y" ]]; then
                tar -xzf "$archive" -C "$destination"
            else
                tar --skip-old-files -xzf "$archive" -C "$destination"
            fi
            status=$?
            ;;
        *.gz)
            # A .gz holds ONE compressed file. Decompress to stdout (-c) and
            # redirect into the chosen destination; the .gz is left untouched.
            out="$destination/$(basename "${archive%.gz}")"
            if [[ -e "$out" ]]; then
                read -r -p "'$out' already exists. Overwrite? (y/n): " answer
                if [[ "$answer" != "y" && "$answer" != "Y" ]]; then
                    echo "Cancelled."
                    return
                fi
            fi
            gzip -dc -- "$archive" > "$out"
            status=$?
            if (( status != 0 )); then
                rm -f -- "$out"
            else
                echo "Decompressed single file: $out"
            fi
            ;;
    esac

    if (( status == 0 )); then
        echo "Extraction completed. Destination: $destination"
        log_action "Extracted: $archive -> $destination"
    else
        echo "Extraction failed. Check the archive and destination permissions."
        log_action "Extraction FAILED: $archive"
    fi
}

view_archive_contents() {
    echo
    local archive
    read -r -p "Enter archive path: " archive
    archive="$(expand_path "$archive")"
    if [[ ! -f "$archive" ]]; then
        echo "Archive not found."
        return
    fi

    case "$archive" in
        *.zip)
            unzip -l "$archive"
            ;;
        *.tar)
            tar -tf "$archive"
            ;;
        *.tar.gz|*.tgz)
            tar -tzf "$archive"
            ;;
        *.gz)
            echo "A .gz file normally contains one compressed file."
            echo "Stored size information (gzip -l):"
            gzip -l "$archive"
            ;;
        *)
            echo "Unsupported archive format."
            ;;
    esac
}

# ----------------------------------------------------------------------
# 6. COMPARE, SEARCH, HISTORY, DELETE (menu options 7-10)
# ----------------------------------------------------------------------
compare_sizes() {
    echo
    local source archive original_bytes archive_bytes
    read -r -p "Enter original file or folder path: " source
    source="$(expand_path "$source")"
    if ! valid_input_path "$source"; then
        echo "Source path not found."
        return
    fi

    read -r -p "Enter resulting archive path: " archive
    archive="$(expand_path "$archive")"
    if [[ ! -f "$archive" ]]; then
        echo "Archive path not found."
        return
    fi

    if [[ -d "$source" ]]; then
        # du -sb = summarize (-s) in bytes (-b); awk keeps only column 1.
        original_bytes=$(du -sb "$source" | awk '{print $1}')
    else
        original_bytes=$(stat -c '%s' "$source")
    fi
    archive_bytes=$(stat -c '%s' "$archive")

    echo "Original size: $original_bytes bytes ($(numfmt --to=iec "$original_bytes"))"
    echo "Archive size:  $archive_bytes bytes ($(numfmt --to=iec "$archive_bytes"))"

    if (( original_bytes > 0 )); then
        local saved=$(( original_bytes - archive_bytes ))
        local percent=$(( saved * 100 / original_bytes ))
        echo "Approximate size reduction: ${percent}%"
        echo "Positive means smaller; negative means the archive is larger."
        if [[ -d "$source" ]]; then
            echo "Note: folder size from du includes directory entries, so it is approximate."
        fi
    else
        echo "Cannot calculate a percentage for a zero-byte source."
    fi
}

search_archives() {
    echo
    local search_dir results
    read -r -p "Directory to search (default: $ARCHIVE_DIR): " search_dir
    search_dir="$(expand_path "${search_dir:-$ARCHIVE_DIR}")"
    if [[ ! -d "$search_dir" ]]; then
        echo "Directory not found."
        return
    fi

    echo "Supported archive files under: $search_dir"
    # -iname is case-insensitive. -o means OR. 2>/dev/null hides
    # "permission denied" noise from folders we cannot read.
    results="$(find "$search_dir" -type f \( \
        -iname '*.zip' -o -iname '*.tar' -o -iname '*.tar.gz' \
        -o -iname '*.tgz' -o -iname '*.gz' \
    \) -print 2> /dev/null)"

    if [[ -z "$results" ]]; then
        echo "No archive files found."
    else
        printf '%s\n' "$results"
        echo
        echo "Total: $(printf '%s\n' "$results" | wc -l) archive file(s) found."
    fi
}

view_history() {
    echo
    if [[ -f "$LOG_FILE" ]]; then
        cat "$LOG_FILE"
    else
        echo "No history has been recorded yet."
    fi
}

delete_archive() {
    echo
    local archive answer
    read -r -p "Enter archive path to delete: " archive
    archive="$(expand_path "$archive")"
    if [[ ! -f "$archive" ]]; then
        echo "File not found."
        return
    fi

    case "$archive" in
        *.zip|*.tar|*.tar.gz|*.tgz|*.gz) ;;
        *) echo "This does not look like a supported archive."; return ;;
    esac

    read -r -p "Permanently delete '$archive'? (y/n): " answer
    if [[ "$answer" == "y" || "$answer" == "Y" ]]; then
        # "--" means: everything after this is a file name, not an option.
        if rm -- "$archive"; then
            echo "Archive deleted."
            log_action "Archive deleted: $archive"
        else
            echo "Could not delete archive."
            log_action "Archive deletion FAILED: $archive"
        fi
    else
        echo "Deletion cancelled."
    fi
}

# ----------------------------------------------------------------------
# 7. MENU AND MAIN LOOP
# ----------------------------------------------------------------------
show_menu() {
    clear
    echo "=============================================="
    echo "       $APP_NAME"
    echo "=============================================="
    echo "1.  Compress file(s) to ZIP"
    echo "2.  Compress a folder to ZIP"
    echo "3.  Create TAR archive"
    echo "4.  Create TAR.GZ archive"
    echo "5.  Extract archive"
    echo "6.  View archive contents"
    echo "7.  Compare sizes"
    echo "8.  Search archives"
    echo "9.  View operation history"
    echo "10. Delete an archive"
    echo "0.  Exit"
    echo "=============================================="
}

main() {
    check_not_root
    check_dependencies

    while true; do
        show_menu
        # If input ends (Ctrl+D), leave cleanly instead of looping forever.
        read -r -p "Enter your choice: " choice || { echo; exit 0; }

        case "$choice" in
            1)  compress_files_zip;     pause_screen ;;
            2)  compress_folder_zip;    pause_screen ;;
            3)  create_tar_archive;     pause_screen ;;
            4)  create_targz_archive;   pause_screen ;;
            5)  extract_archive;        pause_screen ;;
            6)  view_archive_contents;  pause_screen ;;
            7)  compare_sizes;          pause_screen ;;
            8)  search_archives;        pause_screen ;;
            9)  view_history;           pause_screen ;;
            10) delete_archive;         pause_screen ;;
            0)
                echo "Thank you for using $APP_NAME."
                exit 0
                ;;
            *)
                echo "Invalid choice. Enter a number from 0 to 10."
                pause_screen
                ;;
        esac
    done
}

main
