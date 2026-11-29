========================================================================
  Free Windows 11 Single-Folder SHA-256 Hash Checker (v1.3 r3)
========================================================================

Just unzip this folder and double-click RUN_CHECKER.bat - zero installs
and no coding required.

- Hashes top-level files only (non-recursive) inside your chosen folder.
- Outputs folder_hashes.csv inside that folder (UTF-8, Excel-ready). Your
  files are only read; this CSV is the only thing written. If a report
  already exists, the new one gets a dated name instead of replacing it.
  If the folder can't be written to (a CD or locked USB stick), the report
  goes to Documents\SHA256-Checker instead.
- Always writes a CSV header row, even when the folder has no files.
- Safe for paths with spaces, [brackets], and bare drive letters (E:\).
- Locked files are safely logged as ACCESS_DENIED instead of crashing.

------------------------------------------------------------------------
WINDOWS SMARTSCREEN UNBLOCK INSTRUCTIONS
------------------------------------------------------------------------
Because .bat and .ps1 files downloaded from the internet are unsigned,
Windows SmartScreen may show "Windows protected your PC" on first run:
  Option A: Click "More info" -> "Run anyway".
  Option B: Right-click the downloaded .zip file BEFORE extracting ->
            Properties -> check "Unblock" -> Apply / OK -> then extract.
