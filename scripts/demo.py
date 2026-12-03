import argparse
import json
import os
import ssl
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

TOKEN_PATH = "/auth/token"


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Creates, edits and deletes a customer and an order (demo).")
    parser.add_argument("--base-url", help="Single entry point (Ingress). Sets users/orders at once.")
    parser.add_argument("--users-url", default=os.getenv("USERS_URL", "http://localhost:8002"))
    parser.add_argument("--orders-url", default=os.getenv("ORDERS_URL", "http://localhost:8001"))
    parser.add_argument("--username", default=os.getenv("DEMO_USERNAME", "admin"))
    parser.add_argument("--password", default=os.getenv("DEMO_PASSWORD", "admin"))
    parser.add_argument("--insecure", action="store_true", help="Accepts a self-signed TLS certificate")
    args = parser.parse_args()

    if args.base_url:
        args.users_url = args.orders_url = args.base_url.rstrip("/")
    for url in (args.users_url, args.orders_url):
        if urllib.parse.urlparse(url).scheme not in ("http", "https"):
            sys.exit(f"Invalid address (only http/https): {url}")
    return args


def _build_request(method: str, url: str, token: str | None, body: dict | None) -> urllib.request.Request:
    headers = {}
    data = None
    if token:
        headers["Authorization"] = f"Bearer {token}"
    if body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    return urllib.request.Request(url, data=data, headers=headers, method=method)


def call(method: str, url: str, token: str | None = None, body: dict | None = None,
         context: ssl.SSLContext | None = None):
    request = _build_request(method, url, token, body)
    try:
        with urllib.request.urlopen(request, timeout=15, context=context) as resp:
            raw = resp.read()
            status = resp.status
    except urllib.error.HTTPError as exc:
        sys.exit(f"   ✗ {method} {url} -> HTTP {exc.code}: {exc.read().decode(errors='replace')}")
    except urllib.error.URLError as exc:
        sys.exit(f"   ✗ {method} {url} -> no answer ({exc.reason}). Is the environment running?")
    print(f"   ✓ {method} {url} -> HTTP {status}")
    return json.loads(raw) if raw else None


def main() -> None:
    args = parse_args()
    context = ssl._create_unverified_context() if args.insecure else None  # NOSONAR — opção explícita, só para o certificado autoassinado de PRD
    users, orders = args.users_url, args.orders_url

    print("1) Authentication (login on service-users)")
    token = call(
        "POST",
        users.rstrip("/") + TOKEN_PATH,
        body={"username": args.username, "password": args.password},
        context=context,
    )["access_token"]

    print("2) Create a user")
    user = call("POST", f"{users}/users", token, context=context,
                body={"name": "Demo Customer", "email": f"demo.customer.{int(time.time())}@example.com"})
    print(f"     {user}")

    print("3) Create an order for that user")
    order = call("POST", f"{orders}/orders", token, context=context,
                 body={"user_id": user["id"], "item": "Laptop 14\"", "quantity": 1})
    print(f"     {order}")

    print("4) Edit the user (new name)")
    user = call("PUT", f"{users}/users/{user['id']}", token, context=context,
                body={"name": "Demo Customer Ltd.", "email": user["email"]})
    print(f"     {user}")

    print("5) Edit the order (new quantity)")
    order = call("PUT", f"{orders}/orders/{order['id']}", token, context=context,
                 body={"item": order["item"], "quantity": 3})
    print(f"     {order}")

    print("6) List users and orders")
    print(f"     {len(call('GET', f'{users}/users', token, context=context))} users")
    print(f"     {len(call('GET', f'{orders}/orders', token, context=context))} orders")

    print("7) Delete the order")
    call("DELETE", f"{orders}/orders/{order['id']}", token, context=context)

    print("8) Delete the user")
    call("DELETE", f"{users}/users/{user['id']}", token, context=context)

    print("\nDemo finished ✅")


if __name__ == "__main__":
    main()
