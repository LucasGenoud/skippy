# Domain name and HTTPS

Use HTTPS when you open Skippy from outside your home network. Browsers also
need HTTPS for voice recording and offline use.

A reverse proxy receives the HTTPS traffic and sends it to Skippy.

## Before you start

- [Install Skippy](setup.md).
- Point your domain name, such as `notes.example.com`, to your server.
- Open ports 80 and 443 on your server.

## Set the public address

1. In `docker-compose.yml`, add `PUBLIC_URL` to the `server` service. Put your
   own domain name in it:

    ```yaml
    services:
      server:
        environment:
          PUBLIC_URL: https://notes.example.com
    ```

2. If the proxy is on the same machine, let only this machine use port 8787:

    ```yaml
        ports:
          - "127.0.0.1:8787:8787"
    ```

3. Apply the change:

    ```sh
    docker compose up -d
    ```

After this change, use only the public address in the browser.

## Set up the proxy

=== "Caddy"

    Caddy gets the HTTPS certificate for you. Put this in your `Caddyfile`,
    then reload Caddy:

    ```text title="Caddyfile"
    notes.example.com {
        reverse_proxy localhost:8787
    }
    ```

=== "nginx"

    Get a certificate first, for example with Certbot. Then add this server:

    ```nginx
    server {
        listen 443 ssl;
        server_name notes.example.com;

        ssl_certificate     /etc/letsencrypt/live/notes.example.com/fullchain.pem;
        ssl_certificate_key /etc/letsencrypt/live/notes.example.com/privkey.pem;

        client_max_body_size 30m;

        location / {
            proxy_pass http://127.0.0.1:8787;
            proxy_http_version 1.1;
            proxy_set_header Host $host;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection "upgrade";
            proxy_read_timeout 1h;
        }
    }
    ```

=== "Other proxies"

    Send the traffic to port 8787 of your server. Make sure that the proxy
    permits these two things:

    - WebSocket connections, for live sync and chat.
    - Requests of 30 MB, for attached files.

Open `https://notes.example.com` and sign in. If a change on one device does not
show on another device, make sure that the proxy permits WebSocket connections.
