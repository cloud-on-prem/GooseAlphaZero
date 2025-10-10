# Troubleshooting

### Issue: `uv: command not found`

**Solution**: Make sure uv is in your PATH. Restart your terminal or run:

```bash
# macOS/Linux
source ~/.bashrc  # or ~/.zshrc

# Windows
refreshenv
```

### Issue: Python version too old

**Problem**: You see an error like:
```
Because mcp>=1.12.0 depends on Python>=3.10...
```

**Solution**: This project requires Python 3.10 or higher. Let uv install it:

```bash
uv python install 3.12
```

Then try running the MCP server again with uvx.

### Issue: Backend API not responding

**Problem**: The MCP server starts but can't connect to the backend.

**Solution**: The backend API at `http://52.9.199.91:8000` must be online. Test connectivity:

```bash
curl http://52.9.199.91:8000/
```

If this fails, the backend may be down - contact your instructor or the maintainer.
