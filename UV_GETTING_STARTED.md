# Getting Started with uv

Quick setup guide for running GooseAlphaZero with [uv](https://github.com/astral-sh/uv) - a fast Python package manager.

**Requirements**: Internet connection, Python 3.10+ (uv can install this)

---

## Step 1: Install uv

**macOS/Linux:**
```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
```

**Windows:**
```powershell
powershell -c "irm https://astral.sh/uv/install.ps1 | iex"
```

Verify: `uv --version`

---

## Step 2: Ensure Python 3.10+

Check: `python3 --version`

**If you have 3.10+:** Skip to Step 3

**If you have older Python (or none):**
```bash
uv python install 3.12
```

---

## Step 2.1 next run the following command:

```bash
uv sync
```
---

## Step 3: Run the MCP Server

Get your command and run it:

```bash
cd /path/to/GooseAlphaZero
./get-uvx-command.sh
```

Copy and run the command it outputs. That's it!


---

