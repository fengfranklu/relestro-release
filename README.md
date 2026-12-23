# Relestro desktop releases

[Relestro](https://relestro.app/) helps you review release pipelines, track account deadlines and explore local statistics across your applications.

This repository contains public installers, release notes and checksums. The source archives that GitHub generates contain distribution documentation only.

[Latest release](https://github.com/fengfranklu/relestro-release/releases/latest) · [All releases](https://github.com/fengfranklu/relestro-release/releases) · [Customer portal](https://account.relestro.app/downloads) · [Contact sales](https://relestro.app/contact-sales)

## Choose an installer

| Platform | File | Installation folder |
| --- | --- | --- |
| macOS on Apple silicon | `Relestro-Setup-macOS-Apple-Silicon.pkg` | `~/Applications/Relestro.app` |
| Windows x64 | `Relestro-Setup-Windows.exe` | `%LOCALAPPDATA%\Programs\Relestro` |

Close Relestro before installing. Download the installer for your computer from the release assets. Confirm the publisher is **Mclean Systems Research Group, LLC**. If prompted to create an encrypted backup of existing workspaces, save the passphrase in your password manager.

On macOS, open the package and install for your user account. Open Relestro from the Applications folder in your home directory. On Windows, run the installer and open Relestro from the Start menu or installation folder.

## Verify the download

Download `Relestro-SHA256SUMS.txt` from the same release. From your download folder, run the command for your platform and compare its output with the matching entry. If the checksums differ or the signature is invalid, do not install the file.

### macOS

```sh
shasum -a 256 Relestro-Setup-macOS-Apple-Silicon.pkg
pkgutil --check-signature Relestro-Setup-macOS-Apple-Silicon.pkg
```

### Windows PowerShell

```powershell
Get-FileHash .\Relestro-Setup-Windows.exe -Algorithm SHA256
Get-AuthenticodeSignature .\Relestro-Setup-Windows.exe | Format-List Status, SignerCertificate
```

## Remove the application

Quit Relestro. On macOS, move the installed app to the Trash. On Windows, remove the Relestro folder under `%LOCALAPPDATA%\Programs` and its Start menu shortcut. Your workspaces and backups are stored separately.
