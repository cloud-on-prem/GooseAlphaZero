# Troubleshooting

## Common Issues

### Extension Not Loading

**Symptoms**: The AlphaZero extension doesn't appear in Goose or shows errors when trying to use it.

**Solutions**:
- Ensure the command path in the extension configuration is correct
- Verify the command works by running it directly in your terminal
- Check that Python 3.10+ is installed: `python3 --version`
- If you used the Quick Setup, make sure the installation completed successfully
- If you used Manual Setup, verify you ran all steps including `uv sync`

### Memory Extension Conflicts

**Symptoms**: The AlphaZero extension behaves unexpectedly or crashes.

**Solution**: Make sure the "memory" extension is disabled in Goose Desktop. Go to Extensions tab and toggle it off.

### API Key Issues

**Symptoms**: Goose doesn't respond or shows authentication errors.

**Solutions**:
- Verify your OpenRouter API key is valid
- Check that you have sufficient credits in your OpenRouter account
- Try reconfiguring the provider in Goose settings (Settings → Configure Providers → OpenRouter)
- Make sure you selected **Anthropic Claude Sonnet 4.5** as the model

### Path Issues

**Symptoms**: Extension command fails with "file not found" or similar errors.

**Solutions**:
- Use absolute paths (e.g., `/Users/YourUsername/...`) not relative paths
- On Windows, use forward slashes or escape backslashes properly (e.g., `C:/Users/...` or `C:\\Users\\...`)
- Verify the path exists by running `ls /path/to/GooseAlphaZero` (macOS/Linux) or `dir C:\path\to\GooseAlphaZero` (Windows)

## Setup Issues

### Issue: `uv: command not found`

**Solution**: Make sure uv is in your PATH. Restart your terminal or run:

```bash
# macOS/Linux
source ~/.bashrc  # or ~/.zshrc

# Windows
refreshenv
```

If this doesn't work, try reinstalling uv or add it to your PATH manually.

### Issue: Python version too old

**Problem**: You see an error like:
```
Because mcp>=1.12.0 depends on Python>=3.10...
```

**Solution**: This project requires Python 3.10 or higher. Let uv install it:

```bash
uv python install 3.12
```

Then try running `uv sync` again.

### Issue: Backend API not responding

**Problem**: The MCP server starts but can't connect to the backend.

**Solution**: The backend API at `http://52.9.199.91:8000` must be online. Test connectivity:

```bash
curl http://52.9.199.91:8000/
```

If this fails, the backend may be down - contact your instructor or the maintainer.

## Getting Help

If you encounter issues not covered here:

1. Check that all prerequisites are installed correctly
2. Review the installation steps in the [README](./README.md)
3. Try restarting Goose Desktop
4. Check the Goose Desktop logs for error messages
5. Contact your instructor or course administrator for support
