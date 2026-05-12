#!/usr/bin/env python3

import json
import subprocess
import sys


def test_mcp_server():
    """Test that the MCP server starts and completes MCP handshake over stdio."""
    requests = [
        {
            "jsonrpc": "2.0",
            "id": 1,
            "method": "initialize",
            "params": {
                "protocolVersion": "2025-03-26",
                "capabilities": {},
                "clientInfo": {"name": "blackarch-mcp-test", "version": "1.0"},
            },
        },
        {
            "jsonrpc": "2.0",
            "method": "notifications/initialized",
            "params": {},
        },
        {"jsonrpc": "2.0", "id": 2, "method": "tools/list", "params": {}},
    ]
    request_payload = "".join(json.dumps(msg) + "\n" for msg in requests)

    try:
        result = subprocess.run(
            [
                "docker",
                "run",
                "--rm",
                "-i",
                "-e",
                "MCP_TRANSPORT=stdio",
                "blackarch-mcp-server:latest",
            ],
            input=request_payload,
            capture_output=True,
            text=True,
            timeout=15,
        )

        print("Return code:", result.returncode)
        print("STDOUT:", repr(result.stdout))
        print("STDERR:", repr(result.stderr))

        has_initialize_response = '"id":1' in result.stdout and '"result"' in result.stdout
        has_tools_list_response = '"id":2' in result.stdout and '"tools"' in result.stdout
        return result.returncode == 0 and has_initialize_response and has_tools_list_response

    except subprocess.TimeoutExpired:
        print("Server timed out - likely connection issue")
        return False
    except Exception as error:
        print(f"Error running server test: {error}")
        return False


if __name__ == "__main__":
    success = test_mcp_server()
    sys.exit(0 if success else 1)
