#!/usr/bin/env bash
#
# Creates sample files in test_files/ so the File Compression & Extraction
# Manager can be tried straight after cloning the repository.
# Run with:  ./src/setup_test_data.sh

set -u

# Folder that contains this script's parent (the repository root).
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_DIR="$REPO_DIR/test_files"

mkdir -p "$TEST_DIR/sample_folder/subfolder" "$TEST_DIR/My Project Files"

printf 'This is a sample text file for the compression project.\n' > "$TEST_DIR/notes.txt"
printf 'Operating Systems semester project test data.\n' > "$TEST_DIR/readme.txt"
printf 'Nested sample content.\n' > "$TEST_DIR/sample_folder/subfolder/nested.txt"
printf 'Another file inside the sample folder.\n' > "$TEST_DIR/sample_folder/inside.txt"
printf 'spaces test\n' > "$TEST_DIR/My Project Files/a b.txt"

# A large, highly repetitive file that compresses very well.
yes "Operating Systems compression test line" | head -n 20000 > "$TEST_DIR/big_sample.txt"

echo "Test data created in: $TEST_DIR"
