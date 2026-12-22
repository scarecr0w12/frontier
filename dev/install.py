"""Initialize a fresh local database through Frontier's normal web installer."""

import http.client
import secrets
import sys
import time
from pathlib import Path
from urllib.parse import urlencode


def request(port, path, fields=None):
    connection = http.client.HTTPConnection("127.0.0.1", port, timeout=10)
    try:
        if fields is None:
            connection.request("GET", path)
        else:
            connection.request(
                "POST", path, urlencode(fields),
                {"Content-Type": "application/x-www-form-urlencoded"},
            )
        response = connection.getresponse()
        return response.status, response.getheader("Location", ""), response.read()
    finally:
        connection.close()


def expect(result, step, text=None, redirect=None):
    status, location, body = result
    if redirect is not None and status == 302 and location.endswith(redirect):
        return
    if text is not None and status == 200 and text in body:
        return
    raise SystemExit(f"Frontier {step} failed (HTTP {status}). Inspect the web container logs.")


def install(port, database_host, state):
    includes = Path(__file__).resolve().parents[1] / "includes"
    config = includes / "config.php"
    incomplete = state / "install-incomplete"
    if config.exists() and config.stat().st_size:
        if incomplete.exists():
            raise SystemExit("A previous Frontier installation was interrupted. Check the local configuration and database before proceeding.")
        return

    admin_password = state / "admin-password"
    if not admin_password.exists():
        with admin_password.open("x") as output:
            output.write(secrets.token_hex(18) + "\n")
    marker = includes / "ENABLE_INSTALL_TOOL"
    # The tracked FIRST_INSTALL marker is mounted read-only. Use the supported
    # separate marker and clean it up if installation fails.
    with marker.open("x"):
        pass
    try:
        if not config.exists():
            with config.open("x"):
                pass
        wizard = "/install/index.php?lang=en&mode=install&step="
        expect(request(port, wizard + "2"), "requirements check", text=b"step=3")
        incomplete.touch()
        expect(request(port, wizard + "4", {
            "host": database_host, "port": 3306, "user": "frontier",
            "passwort": (state / "db-password").read_text().strip(),
            "dbname": "frontier", "prefix": "uni1_",
        }), "database connection", text=b"step=5")
        expect(request(port, wizard + "6"), "schema initialization", redirect="step=7")
        expect(request(port, wizard + "8", {
            "username": "developer", "password": admin_password.read_text().strip(),
            "email": "developer@example.test",
        }), "administrator creation", text=b"Installation completed!")
        incomplete.unlink()
    finally:
        marker.unlink(missing_ok=True)


def main():
    port, database_host, state = sys.argv[1:]
    port = int(port)
    for _ in range(30):
        try:
            request(port, "/")
        except OSError:
            time.sleep(1)
        else:
            break
    else:
        raise SystemExit("Frontier web server did not start.")
    install(port, database_host, Path(state))
    expect(request(port, "/"), "login page", text=b'name="username"')
    print(f"Frontier is ready on port {port}. Local admin password: {state}/admin-password")


if __name__ == "__main__":
    main()
