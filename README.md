# File Compression & Extraction Manager

A menu-driven Bash utility for Ubuntu Linux that creates, extracts, lists,
compares, searches and deletes archives (ZIP, TAR, TAR.GZ, GZ).

Operating Systems (CSC 355) semester project.

## Features

| Option | Feature |
|---|---|
| 1 | Compress file(s) to ZIP |
| 2 | Compress a folder to ZIP |
| 3 | Create TAR archive |
| 4 | Create TAR.GZ archive |
| 5 | Extract archive (.zip, .tar, .tar.gz, .tgz, .gz) |
| 6 | View archive contents without extracting |
| 7 | Compare original and archive sizes |
| 8 | Search for archive files |
| 9 | View operation history |
| 10 | Delete an archive (with confirmation) |

## Requirements

Ubuntu Linux with Bash, `zip`, `unzip`, `tar`, `gzip`, `coreutils`, `findutils`.

```bash
sudo apt update
sudo apt install -y git zip unzip tar gzip coreutils findutils
```

## Getting started

```bash
git clone https://github.com/[USERNAME]/[REPO-NAME].git
cd [REPO-NAME]
chmod +x src/*.sh
./src/setup_test_data.sh
./src/file_manager.sh
```

Do not run the program with `sudo`. Archives, extracted files and the history
log are stored in `~/FileCompressionManager/`, created automatically.

## Screenshots

![Main menu](docs/screenshots/04_main_menu.png)

## Project structure

```
.
├── src/
│   ├── file_manager.sh
│   └── setup_test_data.sh
├── docs/
│   ├── OS_Project_Report.pdf
│   └── screenshots/
├── .gitignore
└── README.md
```

## Team

| Name | Roll number |
|---|---|
| Abdul Rehman | 24-arid-4924 |
| Anas Rahim | 24-arid-4956 |
| Ahsan Ameer | 24-arid-5000 |
| Samiullah Mubashar | 24-arid-5043 |
| Abubakr Riaz | 24-arid-4992 |

Course: Operating Systems (CSC 355), [University], [Semester].
