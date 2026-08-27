<div align="center">

# ⚡ LTSC24H2 Developer Performance Optimizer

### Aggressive Windows 11 LTSC tuning — without sacrificing stability, developer tools, ASUS power control, or core system services.

[![PowerShell](https://img.shields.io/badge/PowerShell-7%2B-5391FE?logo=powershell&logoColor=white)](https://learn.microsoft.com/powershell/)
[![Windows 11](https://img.shields.io/badge/Windows%2011-LTSC%2024H2-0078D4?logo=windows11&logoColor=white)](https://www.microsoft.com/windows)
[![Build](https://img.shields.io/badge/Target%20Build-26100.x-111827)](#compatibility)
[![Mode](https://img.shields.io/badge/Profile-Aggressive%20%2B%20Safe-success)](#what-it-does)
[![License](https://img.shields.io/badge/License-MIT-yellow.svg)](#license)

**Brutal against background noise. Conservative around the parts that matter.**

</div>

---

## 🚀 What is this?

**LTSC24H2 Developer Performance Optimizer** is a PowerShell-based optimization tool built for **Windows 11 Enterprise LTSC 24H2**.

Its goal is simple:

> Reduce unnecessary background activity as aggressively as possible **without breaking Windows, development workflows, security, virtualization, drivers, or ASUS/Armoury Crate power management**.

This is **not** a random debloat script that disables hundreds of services and hopes Windows still works afterward.

Every system change is intentionally scoped, logged, backed up and designed to be reversible.

The project was originally tuned around an **ASUS TUF Gaming FX706LI** used as a development machine, where **Armoury Crate remains in full control of performance/power behavior**.

---

## 🧠 Design philosophy

```text
Aggressive with:
    telemetry
    consumer content
    suggestions
    background apps
    Edge background processes
    Game DVR
    feedback / CEIP tasks
    explicitly selected non-core services

Protected at all costs:
    power plans
    Armoury Crate
    ASUS control services
    CPU power policy
    Defender
    Firewall
    Windows Update
    SysMain
    Windows Search
    WSL
    Hyper-V
    Docker plumbing
    networking
    audio
    Bluetooth
    storage / GPU / device drivers
```

The script follows one important rule:

> **If a tweak creates more risk than measurable benefit, it does not belong in the default profile.**

---

## ✨ Highlights

- ⚡ Aggressive background optimization profile
- 🛡️ Core Windows services protected
- 🎮 Armoury Crate and ASUS power control untouched
- 🔋 **No `powercfg`, no power-plan switching, no CPU min/max tweaks**
- 👨‍💻 Developer-focused protections for WSL, Hyper-V, Docker and virtualization
- 🔐 Defender, Firewall and Windows Update remain untouched
- 🧠 SysMain and Windows Search remain untouched
- 📊 Read-only system analysis mode
- 💾 Registry, service and scheduled-task state backup
- 🔄 Built-in restore mode
- 📝 Detailed execution logs
- 📈 Before/after process, service, RAM and startup snapshots
- 🧹 Safe temporary-file cleanup
- 🎯 Explicit service/task allowlists instead of blind mass-disabling
- 🚫 Unsupported Windows builds are blocked by default

---

## 🖥️ Compatibility

### Supported target

| Component | Target |
|---|---|
| OS | Windows 11 Enterprise LTSC 24H2 |
| Build family | `26100.x` |
| Architecture | x64 |
| Shell | Windows PowerShell / PowerShell |
| Privileges | Administrator required |

The script validates the detected OS before applying changes.

If the operating system is outside the expected target, `Apply` stops unless `-ForceUnsupportedOS` is explicitly used.

> [!WARNING]
> `-ForceUnsupportedOS` exists for advanced testing. It is **not** recommended for normal use.

---

## 🛡️ What the optimizer will NEVER touch

The default profile deliberately leaves these areas alone:

| Protected area | Status |
|---|:---:|
| Windows power plans | 🔒 Protected |
| CPU minimum/maximum state | 🔒 Protected |
| Hibernation / sleep policy | 🔒 Protected |
| Armoury Crate | 🔒 Protected |
| ASUS control services | 🔒 Protected |
| Windows Defender | 🔒 Protected |
| Windows Firewall | 🔒 Protected |
| Windows Update | 🔒 Protected |
| SysMain | 🔒 Protected |
| Windows Search | 🔒 Protected |
| WSL | 🔒 Protected |
| Hyper-V | 🔒 Protected |
| Docker / HNS / VM compute | 🔒 Protected |
| Networking | 🔒 Protected |
| Audio | 🔒 Protected |
| Bluetooth | 🔒 Protected |
| Device / GPU / storage drivers | 🔒 Protected |

### Why no power tweaks?

On ASUS laptops such as the FX706LI, **Armoury Crate already manages performance behavior dynamically** according to the selected operating mode and thermal profile.

This optimizer intentionally stays out of that control path.

---

## ⚡ What it does

### Privacy & telemetry

The default `Apply` profile can reduce or disable:

- Windows telemetry policy where supported by Enterprise LTSC
- feedback notifications
- Activity Feed
- activity publishing/uploading
- tailored experiences
- advertising ID
- implicit text/ink personalization collection

### Consumer content & suggestions

It disables selected Windows consumer/suggestion policies such as:

- Windows Consumer Features
- cloud-optimized content
- account-state consumer content
- Start/Explorer suggestions
- Soft Landing content
- selected subscribed-content suggestions

### Edge background behavior

Disables:

- Edge background mode
- Edge Startup Boost

This prevents Edge from intentionally remaining resident in memory when it is not needed.

### Background applications

By default, the optimizer restricts Store/UWP background applications.

You can preserve them with:

```powershell
-KeepBackgroundApps
```

### Game DVR

Background game capture is disabled by default.

If you use Xbox Game Bar recording, keep it enabled with:

```powershell
-KeepGameDVR
```

### Services

Only an explicit allowlist is modified.

Current targets include:

| Service | Target | Reason |
|---|---|---|
| `DiagTrack` | Disabled | Connected User Experiences / telemetry |
| `dmwappushservice` | Manual | Diagnostics capability kept on-demand |
| `Fax` | Disabled | Fax service |
| `RemoteRegistry` | Disabled | Remote Registry |
| `RetailDemo` | Disabled | Retail demo mode |
| `MapsBroker` | Manual | Downloaded maps manager |
| `PhoneSvc` | Manual | Phone integration on demand |

Xbox Live services are **not disabled by default**.

They can be explicitly disabled with:

```powershell
-DisableXboxServices
```

### Scheduled tasks

The script targets an explicit list of non-essential telemetry, CEIP, feedback, maps and compatibility tasks.

No broad scheduled-task deletion is performed.

### Temporary files

Standard temporary folders can be cleaned during `Apply`.

Disable this behavior with:

```powershell
-NoTempCleanup
```

---

# 🚀 Quick Start

## 1. Clone the repository

```powershell
git clone https://github.com/YOUR-USERNAME/YOUR-REPOSITORY.git
cd YOUR-REPOSITORY
```

## 2. Open PowerShell as Administrator

The script uses:

```powershell
#requires -RunAsAdministrator
```

so elevated privileges are required for system-level changes.

## 3. Analyze first

```powershell
.\Optimize-LTSC24H2-DEV.ps1 -Mode Analyze
```

`Analyze` is **read-only**.

It does not modify Windows.

It reports:

- detected Windows edition/build
- manufacturer/model
- CPU
- RAM
- GPU
- current process count
- running service count
- RAM usage
- top RAM consumers
- current state of optimization targets
- protected system areas

---

# 🔥 Apply the optimization

Once the analysis looks correct:

```powershell
.\Optimize-LTSC24H2-DEV.ps1 -Mode Apply
```

The script will:

```text
1. Validate the operating system
2. Capture a BEFORE snapshot
3. Attempt to create a System Restore point
4. Back up every registry value it changes
5. Back up targeted service states
6. Back up scheduled-task states
7. Apply the optimization profile
8. Clean temporary files
9. Save a restore manifest
10. Capture an AFTER snapshot
11. Write a complete execution log
```

Restart Windows after `Apply` to establish a clean post-optimization baseline.

---

# 🔄 Restore previous state

Every `Apply` run stores the original state of the settings it modifies.

Restore the latest available run:

```powershell
.\Optimize-LTSC24H2-DEV.ps1 -Mode Restore
```

Restore a specific run:

```powershell
.\Optimize-LTSC24H2-DEV.ps1 -Mode Restore -RestoreRunId 20260827-093100
```

The restore engine can return:

- registry values
- service startup configuration
- service running/stopped state
- scheduled-task enabled/disabled state

> [!IMPORTANT]
> Restart Windows after restoring a previous configuration.

---

# 🎛️ Command-line options

| Parameter | Description |
|---|---|
| `-Mode Analyze` | Read-only system audit. Default mode. |
| `-Mode Apply` | Applies the aggressive-safe optimization profile. |
| `-Mode Restore` | Restores settings from a previous `Apply` run. |
| `-RestoreRunId <id>` | Restores a specific run instead of the latest one. |
| `-DisableXboxServices` | Explicitly disables selected Xbox Live services. |
| `-KeepBackgroundApps` | Leaves Store/UWP background-app behavior unchanged. |
| `-KeepGameDVR` | Leaves Game DVR / Xbox Game Bar capture settings unchanged. |
| `-DisableAnimations` | Opt-in visual animation reduction. |
| `-NoTempCleanup` | Skips temporary-file cleanup. |
| `-NoRestorePoint` | Skips creation of a Windows restore point. |
| `-ForceUnsupportedOS` | Bypasses supported-build protection. Advanced use only. |

---

## 🎯 Example profiles

### Default aggressive-safe

```powershell
.\Optimize-LTSC24H2-DEV.ps1 -Mode Apply
```

### Keep background apps

```powershell
.\Optimize-LTSC24H2-DEV.ps1 -Mode Apply -KeepBackgroundApps
```

### Keep Xbox Game Bar recording

```powershell
.\Optimize-LTSC24H2-DEV.ps1 -Mode Apply -KeepGameDVR
```

### Disable Xbox Live services too

```powershell
.\Optimize-LTSC24H2-DEV.ps1 -Mode Apply -DisableXboxServices
```

### Maximum optional visual reduction

```powershell
.\Optimize-LTSC24H2-DEV.ps1 -Mode Apply -DisableAnimations
```

---

# 📊 Auditing & reports

Every execution creates its own run directory:

```text
C:\LTSC-DEV-OPT\
└── runs\
    └── YYYYMMDD-HHMMSS\
        ├── backup\
        │   └── manifest.json
        │
        ├── reports\
        │   ├── os-before.csv
        │   ├── processes-before.csv
        │   ├── services-before.csv
        │   ├── startup-before.csv
        │   ├── os-after.csv
        │   ├── processes-after.csv
        │   ├── services-after.csv
        │   └── startup-after.csv
        │
        └── run.log
```

`Analyze` generates equivalent `*-analyze.csv` reports without changing system settings.

This makes the optimizer **auditable** instead of relying on vague claims such as “Windows feels faster”.

---

## 📈 Before / after workflow

Recommended validation process:

```text
Fresh boot
   ↓
Analyze
   ↓
Apply
   ↓
Restart
   ↓
Review reports / system behavior
```

Compare:

- process count
- active services
- RAM consumption
- startup entries
- background CPU activity
- application launch behavior
- development workflow stability

> Performance gains depend on the existing Windows configuration and installed software. This project intentionally avoids fake FPS promises or placebo tweaks.

---

# 👨‍💻 Developer-first protections

This project is designed for machines used for software development.

The optimization profile intentionally avoids disabling infrastructure commonly required by:

```text
WSL / WSL2
Hyper-V
Docker Desktop
virtual machines
Node.js
npm / pnpm
PHP
Apache
MySQL / MariaDB
Git
OpenSSH
VS Code
Visual Studio
Android development
ADB / emulators
local development servers
```

The optimizer does not attempt to configure these tools. It simply avoids destructive system tweaks that are likely to interfere with them.

---

# 🧯 Safety model

The optimizer uses several safety layers.

### 1. Default mode is read-only

Running the script without specifying a mode uses:

```powershell
-Mode Analyze
```

### 2. Supported-build validation

Unexpected Windows editions/build families are blocked before `Apply`.

### 3. Explicit allowlists

Services and scheduled tasks are only modified if they exist in the project's explicit target lists.

### 4. Protected-service list

Critical Windows, developer, networking, virtualization and ASUS services are additionally protected from service tuning.

### 5. Restore point

The script attempts to create a Windows System Restore point before applying changes.

### 6. Manifest backup

Original registry, service and task states are stored in:

```text
backup\manifest.json
```

### 7. Restore engine

The built-in `Restore` mode replays the saved state instead of guessing Windows defaults.

### 8. Detailed logs

Every action receives a status such as:

```text
[OK]
[WARN]
[ERROR]
[SKIP]
[PROTECT]
```

---

# 🧪 Recommended testing

Before considering a release stable:

- [ ] Run `Analyze` on a clean LTSC 24H2 installation
- [ ] Inspect all target services/tasks
- [ ] Run `Apply`
- [ ] Restart Windows
- [ ] Verify Armoury Crate modes
- [ ] Verify Windows Update
- [ ] Verify Defender / Firewall
- [ ] Verify Wi-Fi / Ethernet
- [ ] Verify Bluetooth
- [ ] Verify audio
- [ ] Verify sleep / resume
- [ ] Verify WSL2
- [ ] Verify Docker / virtualization if installed
- [ ] Verify Git / SSH
- [ ] Verify development stack
- [ ] Test `Restore`
- [ ] Restart again and confirm restored state

---

# 📁 Repository structure

Recommended structure:

```text
LTSC24H2-Developer-Optimizer/
│
├── Optimize-LTSC24H2-DEV.ps1
├── README.md
├── CHANGELOG.md
├── LICENSE
│
└── docs/
    └── screenshots/
```

Future releases may split functionality into modules once the single-file implementation is fully validated.

---

# 🗺️ Roadmap

### v2.x

- [x] Read-only Analyze mode
- [x] Aggressive-safe Apply mode
- [x] Registry rollback
- [x] Service rollback
- [x] Scheduled-task rollback
- [x] Before/after CSV snapshots
- [x] ASUS / Armoury Crate protection
- [x] Developer environment protection philosophy
- [ ] Automatic before/after summary report
- [ ] Interactive terminal UI
- [ ] Dry-run preview of every planned change
- [ ] Configuration presets
- [ ] Hash/integrity verification
- [ ] Automated test matrix
- [ ] GitHub Releases
- [ ] Short bootstrap command

---

# ⚠️ Disclaimer

This project modifies Windows policies, registry values, services and scheduled tasks.

Although the tool is intentionally designed around explicit allowlists, backups and restoration, **system optimization always carries some risk**.

Use it only if you understand what the script changes.

Recommended before `Apply`:

1. Read the script.
2. Run `Analyze`.
3. Keep important data backed up independently.
4. Confirm the detected Windows build.
5. Do not use `-ForceUnsupportedOS` casually.

No optimization script should be treated as a substitute for proper backups.

---

# 🤝 Contributions

Issues, testing results and pull requests are welcome.

When proposing a new tweak, include:

- what Windows component it changes
- measurable benefit or clear reason
- potential side effects
- whether it affects developer workflows
- whether it is reversible
- restoration procedure

Tweaks whose only justification is *“fewer services = faster Windows”* should not be added without evidence.

---

# 📜 License

Recommended license: **MIT**.

Add a `LICENSE` file to the repository before publishing the project as an MIT-licensed release.

---

<div align="center">

## ⚡ Optimize the noise. Protect the system.

**Windows 11 LTSC 24H2 • Developer Performance • ASUS-friendly • Reversible**

Built for people who want a fast workstation — **not a broken Windows installation with fewer processes.**

</div>
